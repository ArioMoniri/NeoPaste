cask "neopaste" do
  version "1.6.0"
  sha256 "032f4fb1dd016ba22776ffef90d5b82996c8e5f76a52409e83fce878f016346c"

  url "https://github.com/ArioMoniri/NeoPaste/releases/download/v#{version}/NeoPaste-#{version}.dmg"
  name "NeoPaste"
  desc "Save clipboard contents as a file with one shortcut"
  homepage "https://github.com/ArioMoniri/NeoPaste"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates true
  depends_on macos: ">= :ventura"

  app "NeoPaste.app"
  binary "#{appdir}/NeoPaste.app/Contents/Resources/neopaste"

  zap trash: [
    "~/Library/Application Support/com.Falcon.NeoPaste",
    "~/Library/Preferences/com.Falcon.NeoPaste.plist",
  ]
end
