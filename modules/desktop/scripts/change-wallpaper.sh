OPTIONS="daily\nrandom\ngallery\nexit"
SELECTION=$(printf "$OPTIONS" | fuzzel --dmenu)
WALLPAPER_DIR="$HOME/Pictures/walls"
WALLPAPER_LINK="$HOME/Pictures/wallpaper"

set_wallpaper() {
  IMAGE="$1"
  [ -z "$IMAGE" ] && return 1

  ln -sf "$IMAGE" "$WALLPAPER_LINK"

  systemctl --user restart swaybg.service

  matugen image "$IMAGE"
}

random() {
  IMAGE=$(find -L "$WALLPAPER_DIR" -type f \
    \( -iname "*.jpg" -o -iname "*.png" -o -iname "*.jpeg" \) |
    shuf -n 1)

  set_wallpaper "$IMAGE"
}

gallery() {
  tmp_dir=$(mktemp -d)
  trap 'rm -rf "$tmp_dir"' EXIT

  find -L "$WALLPAPER_DIR" -type f \
    \( -iname "*.jpg" -o -iname "*.png" -o -iname "*.jpeg" \) |
    sort > "$tmp_dir/walls"

  foot -a foot-floating -e sh -c "
    fzf --reverse --prompt 'Wallpaper: ' --delimiter / --with-nth -1 \
      --preview 'chafa -f sixel -s \${FZF_PREVIEW_COLUMNS}x\$((FZF_PREVIEW_LINES - 1)) {}' \
      --preview-window right,60% \
      < '$tmp_dir/walls' > '$tmp_dir/picked'
  "

  set_wallpaper "$(cat "$tmp_dir/picked")"
}

daily() {
  BING_URL=$(curl -s https://bing.npanuhin.me/US/en.json |
    jq -r 'max_by(.date) | .bing_url')
  if [ -z "$BING_URL" ] || [ "$BING_URL" = "null" ]; then
    return 1
  fi
  BING_FILE="$WALLPAPER_DIR/bing_daily.jpg"
  if curl -s "$BING_URL" -o "$BING_FILE"; then
    set_wallpaper "$BING_FILE"
  fi
}

case "$SELECTION" in
"daily") daily ;;
"random") random ;;
"gallery") gallery ;;
"exit") exit 0 ;;
esac
