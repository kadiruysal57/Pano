# kur.sh ve paketle.sh tarafından geçici bir klasörde açılır.
sparkle_hazirla() {
  local cache="$HOME/Library/Caches/com.pano.app"
  local archive="Sparkle-2.11.1.tar.xz"
  local digest="d1ab0b72bb04127d1bc3c530a65521a69399149c772d18937e4b5a18a73ade98"
  mkdir -p "$cache" "$1"
  if ! (cd "$cache" && echo "$digest  $archive" | shasum -a 256 -c - >/dev/null 2>&1); then
    curl -fLsS --retry 2 "https://github.com/sparkle-project/Sparkle/releases/download/2.11.1/$archive" -o "$1/$archive"
    (cd "$1" && echo "$digest  $archive" | shasum -a 256 -c -) || return 1
    cp "$1/$archive" "$cache/$archive"
  fi
  (cd "$cache" && echo "$digest  $archive" | shasum -a 256 -c -) || return 1
  tar -xf "$cache/$archive" -C "$1" Sparkle.framework LICENSE bin
}
