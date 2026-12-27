cask "pano" do
  version "1.2.1"
  sha256 "b6c7b9dcaedcba594e935f864e50a078ec4a91e7becbf9342e547ea5f747e7c7"

  url "https://github.com/kadiruysal57/Pano/releases/download/v#{version}/Pano-#{version}.dmg"
  name "Pano"
  desc "Menu bar clipboard manager for sequential pasting"
  homepage "https://github.com/kadiruysal57/Pano"

  depends_on macos: :ventura

  app "Pano.app"
end
