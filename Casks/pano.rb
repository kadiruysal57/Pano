cask "pano" do
  version "1.3.1"
  sha256 "67b937bfb0e608c31b0d4904f6dc75b1418b4f772efedccbe48eb255211cebe2"

  url "https://github.com/kadiruysal57/Pano/releases/download/v#{version}/Pano-#{version}.dmg"
  name "Pano"
  desc "Menu bar clipboard manager for sequential pasting"
  homepage "https://github.com/kadiruysal57/Pano"

  depends_on macos: :ventura

  app "Pano.app"
end
