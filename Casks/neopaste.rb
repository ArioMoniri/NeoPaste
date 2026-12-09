cask "neopaste" do
  version "1.9.0"
  sha256 "2d72564918c50ea04dd67f398c75798c90c15562389ffe71fb2069f1e90985a1"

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
