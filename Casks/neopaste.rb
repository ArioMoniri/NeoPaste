cask "neopaste" do
  version "1.8.0"
  sha256 "db32da1ad0f7b710a857ccee7d6ff8754c612c03ba3fbb894aea95465efbcea1"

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
