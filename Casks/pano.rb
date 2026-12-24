cask "pano" do
  version "1.0.1"
  sha256 "18860e46806131584d2035876d37b7ba5f657ba69431d3554052cfd057fa9b31"

  url "https://github.com/kadiruysal57/Pano/releases/download/v#{version}/Pano-#{version}.dmg"
  name "Pano"
  desc "Menu bar clipboard manager for sequential pasting"
  homepage "https://github.com/kadiruysal57/Pano"

  depends_on macos: :ventura

  app "Pano.app"
end
