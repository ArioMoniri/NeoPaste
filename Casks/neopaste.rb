cask "neopaste" do
  version "1.6.1"
  sha256 "fdd4038cad20608105fb5608d74080848641ce833a027165df74d8b66ae0e427"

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
