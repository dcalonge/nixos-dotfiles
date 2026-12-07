
wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle
if wpctl get-volume @DEFAULT_AUDIO_SOURCE@ | grep -q "[MUTED]"; then
  notify-send "󰍭" "Mic muted" -t 1000 -u low -c "osd" --hint=string:x-dunst-stack-tag:osd
else
  notify-send "󰍬" "Mic on" -t 1000 -u low -c "osd" --hint=string:x-dunst-stack-tag:osd
fi
