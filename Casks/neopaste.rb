cask "neopaste" do
  version "1.8.3"
  sha256 "b7bfbe8f2a2ba34f4c3e383f84dbef091b7f0944e1612fb5068d7bd269246cf8"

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
