cask "pano" do
  version "1.2.0"
  sha256 "33bb2899aeff80763aa1e60aabe60038e3905dd296599e20065b6fcd3e88a16f"

  url "https://github.com/kadiruysal57/Pano/releases/download/v#{version}/Pano-#{version}.dmg"
  name "Pano"
  desc "Menu bar clipboard manager for sequential pasting"
  homepage "https://github.com/kadiruysal57/Pano"

  depends_on macos: :ventura

  app "Pano.app"
end
