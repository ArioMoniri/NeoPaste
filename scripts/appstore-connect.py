#!/usr/bin/env python3
"""App Store Connect helper for the App Store workflows.

Prints the app's price, versions, builds, screenshots and preview videos. Environment:
  ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY  App Store Connect API key (.p8 contents)
  BUNDLE_ID          the app's bundle ID
  CANCEL_REVIEW      "true" to withdraw the version waiting for or in review first
  UPLOAD_PREVIEWS    "true" to upload fastlane/app-previews/en-US/*.mp4 to the editable version
                     (fastlane's deliver uploads screenshots only, not preview videos)
"""
import glob, hashlib, json, os, sys, time, urllib.request, urllib.error
import jwt

for name in ("ASC_KEY_ID", "ASC_ISSUER_ID", "ASC_PRIVATE_KEY"):
    if not os.environ.get(name):
        sys.exit(f"::error::Missing repository secret {name}")

now = int(time.time())
token = jwt.encode(
    {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
    os.environ["ASC_PRIVATE_KEY"], algorithm="ES256", headers={"kid": os.environ["ASC_KEY_ID"]})

def get(path, method="GET", payload=None, quiet=False):
    url = path if path.startswith("https://") else "https://api.appstoreconnect.apple.com" + path
    data = json.dumps(payload).encode() if payload is not None else None
    request = urllib.request.Request(url, data=data, method=method, headers={
        "Authorization": f"Bearer {token}", "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            body = response.read()
            return json.loads(body) if body else {}
    except urllib.error.HTTPError as error:
        if not quiet:
            print(f"{path}: HTTP {error.code} {error.read().decode()[:300]}")
        return None

apps = get(f"/v1/apps?filter[bundleId]={os.environ['BUNDLE_ID']}")
if not apps or not apps["data"]:
    sys.exit("::error::No app with this bundle ID on App Store Connect")
app = apps["data"][0]
print(f"App: {app['attributes']['name']} ({app['id']})")

if os.environ.get("CANCEL_REVIEW") == "true":
    print("\n== Withdrawing from review ==")
    active = "WAITING_FOR_REVIEW,IN_REVIEW,READY_FOR_REVIEW,UNRESOLVED_ISSUES"
    submissions = get(f"/v1/reviewSubmissions?filter[app]={app['id']}&filter[state]={active}") or {}
    if not submissions.get("data"):
        print("  Nothing is waiting for review.")
    for submission in submissions.get("data", []):
        result = get(f"/v1/reviewSubmissions/{submission['id']}", method="PATCH", payload={
            "data": {"type": "reviewSubmissions", "id": submission["id"], "attributes": {"canceled": True}}})
        state = (result or {}).get("data", {}).get("attributes", {}).get("state", "failed")
        print(f"  Review submission {submission['id']}: {state}")
        if result is None:
            sys.exit("::error::Couldn't withdraw the review submission")

print("\n== Price ==")
schedule = get(f"/v1/apps/{app['id']}/appPriceSchedule?include=baseTerritory,manualPrices")
if schedule:
    base = next((i for i in schedule.get("included", []) if i["type"] == "territories"), None)
    if base:
        print(f"Base territory: {base['id']} ({base['attributes'].get('currency', '')})")
    prices = get(f"/v1/appPriceSchedules/{app['id']}/manualPrices?include=appPricePoint,territory&limit=50")
    if prices and prices["data"]:
        points = {i["id"]: i for i in prices.get("included", []) if i["type"] == "appPricePoints"}
        for price in prices["data"]:
            point_id = price["relationships"]["appPricePoint"]["data"]["id"]
            point = points.get(point_id, {}).get("attributes", {})
            start = price["attributes"].get("startDate") or "now"
            print(f"  customer price {point.get('customerPrice', '?')}, proceeds {point.get('proceeds', '?')}, from {start}")
    else:
        print("  No price set yet.")
else:
    print("  No price schedule yet (Pricing and Availability was never saved).")

print("\n== Versions ==")
versions = get(f"/v1/apps/{app['id']}/appStoreVersions?limit=10")
for version in (versions or {}).get("data", []):
    attributes = version["attributes"]
    print(f"  {attributes['versionString']}: {attributes.get('appVersionState') or attributes.get('appStoreState')}")

print("\n== Review submissions ==")
submissions = get(f"/v1/reviewSubmissions?filter[app]={app['id']}&include=items,appStoreVersionForReview&limit=10")
for submission in (submissions or {}).get("data", []):
    attributes = submission["attributes"]
    version = (submission["relationships"].get("appStoreVersionForReview", {}).get("data") or {}).get("id")
    versions_by_id = {v["id"]: v["attributes"]["versionString"] for v in (versions or {}).get("data", [])}
    print(f"  {attributes.get('state')}: version {versions_by_id.get(version, version)}, "
          f"submitted {attributes.get('submittedDate') or 'never'}, platform {attributes.get('platform')}")
    items = get(f"/v1/reviewSubmissions/{submission['id']}/items") or {}
    for item in items.get("data", []):
        print(f"    item {item['attributes'].get('state')}")
for version in (versions or {}).get("data", []):
    build = (get(f"/v1/appStoreVersions/{version['id']}/build", quiet=True) or {}).get("data")
    if build:
        attributes = build["attributes"]
        print(f"  {version['attributes']['versionString']} uses build {attributes['version']}: "
              f"{attributes.get('processingState')}, export compliance "
              f"{'answered' if attributes.get('usesNonExemptEncryption') is not None else 'not answered'}")

print("\n== Builds ==")
builds = get(f"/v1/builds?filter[app]={app['id']}&sort=-uploadedDate&limit=5")
for build in (builds or {}).get("data", []):
    attributes = build["attributes"]
    print(f"  build {attributes['version']}: {attributes.get('processingState')}, uploaded {attributes.get('uploadedDate')}")

def media(version):
    """Prints and returns the en-US screenshot and preview sets of a version."""
    localizations = get(f"/v1/appStoreVersions/{version['id']}/appStoreVersionLocalizations") or {}
    for localization in localizations.get("data", []):
        if localization["attributes"]["locale"] != "en-US":
            continue
        for kind, items in (("appScreenshotSets", "appScreenshots"), ("appPreviewSets", "appPreviews")):
            sets = get(f"/v1/appStoreVersionLocalizations/{localization['id']}/{kind}") or {}
            if not sets.get("data"):
                print(f"    {items}: none")
            for media_set in sets.get("data", []):
                files = get(f"/v1/{kind}/{media_set['id']}/{items}") or {}
                states = [(f["attributes"].get("fileName"), (f["attributes"].get("assetDeliveryState") or {}).get("state"))
                          for f in files.get("data", [])]
                label = media_set["attributes"].get("screenshotDisplayType") or media_set["attributes"].get("previewType")
                print(f"    {items} ({label}): {len(states)} {states}")
        return localization
    print("    no en-US localization")
    return None

print("\n== Screenshots and preview videos ==")
# The version that can still take new media: the one being released (APP_VERSION) when the
# App Store workflow runs this, otherwise the first one not yet submitted.
EDITABLE = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED")
wanted = os.environ.get("APP_VERSION", "").strip()
editable = None
for index, version in enumerate((versions or {}).get("data", [])):
    attributes = version["attributes"]
    state = attributes.get("appVersionState") or attributes.get("appStoreState")
    chosen = state in EDITABLE and (attributes["versionString"] == wanted if wanted else editable is None)
    if index >= 3 and not chosen:
        continue
    print(f"  {attributes['versionString']} ({state}):")
    localization = media(version)
    if chosen:
        editable = (version, localization)

if os.environ.get("UPLOAD_PREVIEWS") == "true":
    print("\n== Uploading preview videos ==")
    files = sorted(glob.glob("fastlane/app-previews/en-US/*.mp4"))
    if not files:
        sys.exit("::error::No videos in fastlane/app-previews/en-US")
    if editable is None or editable[1] is None:
        sys.exit("::error::No version can be edited now. A version waiting for or in review is locked: "
                 "withdraw it (cancel_review) or wait for a new version, then run this again.")
    version, localization = editable
    sets = get(f"/v1/appStoreVersionLocalizations/{localization['id']}/appPreviewSets") or {}
    preview_set = next((s for s in sets.get("data", []) if s["attributes"]["previewType"] == "DESKTOP"), None)
    if preview_set is None:
        preview_set = get("/v1/appPreviewSets", "POST", {"data": {
            "type": "appPreviewSets", "attributes": {"previewType": "DESKTOP"},
            "relationships": {"appStoreVersionLocalization": {"data": {
                "type": "appStoreVersionLocalizations", "id": localization["id"]}}}}})["data"]
    for old in (get(f"/v1/appPreviewSets/{preview_set['id']}/appPreviews") or {}).get("data", []):
        get(f"/v1/appPreviews/{old['id']}", "DELETE")
        print(f"  removed the old {old['attributes'].get('fileName')}")
    for path in files:
        data = open(path, "rb").read()
        name = os.path.basename(path)
        preview = get("/v1/appPreviews", "POST", {"data": {
            "type": "appPreviews",
            "attributes": {"fileName": name, "fileSize": len(data), "mimeType": "video/mp4"},
            "relationships": {"appPreviewSet": {"data": {"type": "appPreviewSets", "id": preview_set["id"]}}}}})
        if preview is None:
            sys.exit(f"::error::Apple refused {name}")
        preview = preview["data"]
        for operation in preview["attributes"]["uploadOperations"]:
            chunk = data[operation["offset"]:operation["offset"] + operation["length"]]
            headers = {h["name"]: h["value"] for h in operation.get("requestHeaders", [])}
            request = urllib.request.Request(operation["url"], data=chunk, method=operation["method"], headers=headers)
            urllib.request.urlopen(request, timeout=120).read()
        done = get(f"/v1/appPreviews/{preview['id']}", "PATCH", {"data": {
            "type": "appPreviews", "id": preview["id"],
            "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
        if done is None:
            sys.exit(f"::error::Couldn't finish uploading {name}")
        print(f"  uploaded {name} ({len(data)} bytes)")
    for _ in range(20):
        time.sleep(30)
        previews = (get(f"/v1/appPreviewSets/{preview_set['id']}/appPreviews") or {}).get("data", [])
        states = [(p["attributes"]["assetDeliveryState"] or {}).get("state") for p in previews]
        print(f"  processing: {states}")
        if all(state in ("COMPLETE", "FAILED") for state in states):
            break
    if any(state == "FAILED" for state in states):
        errors = [(p["attributes"]["assetDeliveryState"] or {}).get("errors") for p in previews]
        sys.exit(f"::error::Apple couldn't process a video: {errors}")
