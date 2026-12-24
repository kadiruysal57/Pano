cask "pano" do
  version "1.0.0"
  sha256 "4a97742772ede0adc9ff7bd9a66b8bca34da08cba767ecb49db6b65a8b54bb58"

  url "https://github.com/kadiruysal57/Pano/releases/download/v#{version}/Pano-#{version}.dmg"
  name "Pano"
  desc "Menu bar clipboard manager for sequential pasting"
  homepage "https://github.com/kadiruysal57/Pano"

  depends_on macos: ">= :ventura"

  app "Pano.app"
end
