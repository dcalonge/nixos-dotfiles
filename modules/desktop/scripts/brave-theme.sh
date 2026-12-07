dir="$1"
manifest="$dir/manifest.json"

mkdir -p "$dir/images"

png() {
  rgb=$(jq -r ".theme.colors.$2 | join(\",\")" "$manifest")
  magick -size "$3" "xc:rgb($rgb)" "$dir/images/$1.png"
}

png theme_frame frame 80x60
png theme_frame_inactive frame_inactive 80x60
png theme_frame_incognito frame_incognito 80x60
png theme_toolbar toolbar 320x120
png theme_tab_background frame 64x64
png theme_ntp_background ntp_background 1920x1080

jq '.theme.images = {
  theme_frame: "images/theme_frame.png",
  theme_frame_inactive: "images/theme_frame_inactive.png",
  theme_frame_incognito: "images/theme_frame_incognito.png",
  theme_toolbar: "images/theme_toolbar.png",
  theme_tab_background: "images/theme_tab_background.png",
  theme_ntp_background: "images/theme_ntp_background.png"
}' "$manifest" >"$manifest.tmp"
mv "$manifest.tmp" "$manifest"

rm -f "$dir/Cached Theme.pak"
