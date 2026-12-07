
sleep 0.2
brightness=$(cat /sys/class/leds/input*::capslock/brightness | grep -q 1 && echo 1 || echo 0)

if [ "$brightness" -eq 1 ]; then
  notify-send "󰪛" "Caps Lock on" -t 1000 -u low -c "osd" --hint=string:x-dunst-stack-tag:osd
elif [ "$brightness" -eq 0 ]; then
  notify-send "󰪛" "Caps Lock off" -t 1000 -u low -c "osd" --hint=string:x-dunst-stack-tag:osd
else
  echo "Unknown state: $brightness"
fi
