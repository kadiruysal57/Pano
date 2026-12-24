cask "pano" do
  version "1.1.0"
  sha256 "dfbfb69599033c8ca30178725f98f8e1d6e4b03c92a9af862083bf958a957c15"

  url "https://github.com/kadiruysal57/Pano/releases/download/v#{version}/Pano-#{version}.dmg"
  name "Pano"
  desc "Menu bar clipboard manager for sequential pasting"
  homepage "https://github.com/kadiruysal57/Pano"

  depends_on macos: :ventura

  app "Pano.app"
end
