cask "pano" do
  version "1.3.0"
  sha256 "3a9fe19dd03780160bdaac3af6e333c7b81c9a8df43c9d9b3e8fbc9cd0d56cdd"

  url "https://github.com/kadiruysal57/Pano/releases/download/v#{version}/Pano-#{version}.dmg"
  name "Pano"
  desc "Menu bar clipboard manager for sequential pasting"
  homepage "https://github.com/kadiruysal57/Pano"

  depends_on macos: :ventura

  app "Pano.app"
end
