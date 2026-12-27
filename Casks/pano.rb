cask "pano" do
  version "1.3.2"
  sha256 "161d4ff1e6e3d775b1145170585009b803b922f1fdcb9f605a2401a1eaa56dfa"

  url "https://github.com/kadiruysal57/Pano/releases/download/v#{version}/Pano-#{version}.dmg"
  name "Pano"
  desc "Menu bar clipboard manager for sequential pasting"
  homepage "https://github.com/kadiruysal57/Pano"

  depends_on macos: :ventura

  app "Pano.app"
end
