#!/usr/bin/env bash
# Waybar weather module + terminal forecast popup, backed by Open-Meteo.
# The popup reuses the bar's cached response, so opening it is instant.

cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}"
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
cache_subdir="$cache_dir/waybar-weather"
cache_file="$cache_subdir/waybar-weather.json"
raw_file="$cache_subdir/waybar-weather-raw.json"
raw_key_file="$cache_subdir/waybar-weather-raw-key"
air_file="$cache_subdir/waybar-weather-air.json"
air_key_file="$cache_subdir/waybar-weather-air-key"
auto_file="$cache_subdir/waybar-weather-auto"
location_file="$config_dir/waybar/weather-location"

esc=$'\033'
reset="${esc}[0m"
bold="${esc}[1m"
dim="${esc}[2m"

fallback() {
  if [ -s "$cache_file" ]; then
    cat "$cache_file"
  else
    printf '{"text":"󰖐 --°C","tooltip":"Weather unavailable"}\n'
  fi
  exit 0
}

icon_for() {
  local code=$1 day=${2:-1}
  case "$code" in
  0 | 1) [ "$day" = 0 ] && printf '󰖔' || printf '󰖙' ;;
  2) [ "$day" = 0 ] && printf '󰼱' || printf '󰖕' ;;
  3) printf '󰖐' ;;
  45 | 48) printf '󰖑' ;;
  51 | 53 | 55 | 61 | 80) [ "$day" = 0 ] && printf '󰼳' || printf '󰖗' ;;
  71 | 73 | 75 | 77 | 85 | 86) printf '󰖘' ;;
  56 | 57 | 66 | 67) printf '󰙿' ;;
  95 | 96 | 99) printf '󰙾' ;;
  63 | 65 | 81 | 82) printf '󰖗' ;;
  *) printf '󰨹' ;;
  esac
}

desc_for() {
  case "$1" in
  0) echo "Clear sky" ;;
  1) echo "Mainly clear" ;;
  2) echo "Partly cloudy" ;;
  3) echo "Overcast" ;;
  45 | 48) echo "Fog" ;;
  51 | 53 | 55) echo "Drizzle" ;;
  56 | 57) echo "Freezing drizzle" ;;
  61 | 63 | 65) echo "Rain" ;;
  66 | 67) echo "Freezing rain" ;;
  71 | 73 | 75) echo "Snow" ;;
  77) echo "Snow grains" ;;
  80 | 81 | 82) echo "Rain showers" ;;
  85 | 86) echo "Snow showers" ;;
  95) echo "Thunderstorm" ;;
  96 | 99) echo "Thunderstorm with hail" ;;
  *) echo "Unknown" ;;
  esac
}

round() {
  local n
  n=$(printf '%.0f' "$1")
  [ "$n" = "-0" ] && n=0
  printf '%s' "$n"
}

fmt_uv() {
  local v
  v=$(printf '%.1f' "$1")
  printf '%s' "${v%.0}"
}

compass() {
  local dirs=(N NE E SE S SW W NW)
  printf '%s' "${dirs[$(((($(round "$1") + 22) / 45) % 8))]}"
}

geocode() {
  curl -fsS --max-time 5 --get \
    --data-urlencode "name=$1" \
    --data "count=1&language=en&format=json" \
    https://geocoding-api.open-meteo.com/v1/search 2>/dev/null |
    jq -er 'select(.results and (.results | length) > 0) | .results[0]
      | select(.latitude != null and .longitude != null)
      | [.latitude, .longitude, ([.name, .country] | map(select(. != null and . != "")) | join(", "))] | @tsv'
}

auto_location() {
  if [ -s "$auto_file" ] && [ -z "$(find "$auto_file" -mmin +1440 2>/dev/null)" ]; then
    cat "$auto_file"
    return 0
  fi

  local detected
  detected=$(
    curl -fsS --max-time 5 https://ipwho.is/ 2>/dev/null |
      jq -er 'select(.success != false and .latitude != null and .longitude != null)
        | [.latitude, .longitude, ([.city, .country] | map(select(. != null and . != "")) | join(", "))] | @tsv'
  ) || detected=""

  if [ -n "$detected" ]; then
    mkdir -p "$cache_subdir"
    printf '%s\n' "$detected" >"$auto_file.$$" && mv "$auto_file.$$" "$auto_file"
    printf '%s\n' "$detected"
  elif [ -s "$auto_file" ]; then
    cat "$auto_file"
  fi
}

resolve_location() {
  if [ -s "$location_file" ]; then
    local mode lat lon label
    IFS=$'\t' read -r mode lat lon label <"$location_file" || true
    if [ "$mode" = manual ] && [ -n "${lat:-}" ] && [ -n "${lon:-}" ]; then
      printf '%s\t%s\t%s\n' "$lat" "$lon" "$label"
      return 0
    fi
  fi
  auto_location
}

clear_cache() { rm -f "$raw_file" "$raw_key_file" "$air_file" "$air_key_file"; }
refresh_bar() { pkill -SIGRTMIN+8 '^(waybar|\.waybar-wrapped)$' 2>/dev/null; }

save_location() {
  mkdir -p "$config_dir/waybar"
  if [ "$1" = manual ]; then
    printf 'manual\t%s\t%s\t%s\n' "$2" "$3" "$4" >"$location_file.$$"
    mv "$location_file.$$" "$location_file"
  else
    printf 'auto\n' >"$location_file.$$"
    mv "$location_file.$$" "$location_file"
  fi
  clear_cache
}

# Reuse the last response for the same place for 10 minutes; fall back to it
# when the network is down.
cached() { # url lat lon data-file key-file
  local key="$2,$3" json cache_ok tmp
  [ -s "$4" ] && [ "$(cat "$5" 2>/dev/null)" = "$key" ] && cache_ok=1
  if [ -n "$cache_ok" ] && [ -z "$(find "$4" -mmin +10 2>/dev/null)" ]; then
    cat "$4"
    return 0
  fi
  if json=$(curl -fsS --max-time 6 "$1" 2>/dev/null); then
    mkdir -p "$cache_subdir"
    tmp="$4.$$"
    printf '%s\n' "$json" >"$tmp" && mv "$tmp" "$4"
    tmp="$5.$$"
    printf '%s\n' "$key" >"$tmp" && mv "$tmp" "$5"
    printf '%s\n' "$json"
    return 0
  fi
  [ -n "$cache_ok" ] && cat "$4" && return 0
  return 1
}

get_weather() {
  cached "https://api.open-meteo.com/v1/forecast?latitude=$1&longitude=$2&current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,wind_direction_10m,weather_code,is_day&hourly=temperature_2m,precipitation_probability,weather_code,is_day,uv_index&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum,wind_speed_10m_max,uv_index_max,sunrise,sunset&timezone=auto&forecast_days=7" "$1" "$2" "$raw_file" "$raw_key_file"
}

get_air() {
  cached "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=$1&longitude=$2&hourly=european_aqi&timezone=auto&forecast_days=7" "$1" "$2" "$air_file" "$air_key_file"
}

# Current conditions plus the current hour's rain chance, UV and AQI, as TSV.
current_data() { # json air
  jq -r --argjson air "$2" '
    . as $w
    | $w.current as $c
    | ($c.time[0:13]) as $t
    | ($w.hourly.time | map(. >= $t) | index(true)) as $i
    | (($air.hourly.time // []) | map(. >= $t) | index(true)) as $ai
    | [$c.weather_code, $c.temperature_2m, $c.apparent_temperature,
       $c.relative_humidity_2m, $c.wind_speed_10m, $c.wind_direction_10m,
       $c.is_day, $c.time,
       ($w.hourly.precipitation_probability[($i // 0)] // 0),
       ($w.hourly.uv_index[($i // 0)] // 0),
       (($air.hourly.european_aqi // [])[($ai // 0)] // 0)]
    | @tsv' <<<"$1"
}

# shortcut: Open-Meteo has no alert feed, so these are threshold warnings, not official alerts; swap in an alert API when one is available.
weather_alerts() {
  jq -r '
    .daily as $d
    | range(0; ($d.time | length)) as $i
    | [
        (if $d.weather_code[$i] >= 95 then "Thunderstorm" else empty end),
        (if $d.precipitation_sum[$i] >= 20 then "Heavy rain" else empty end),
        (if $d.wind_speed_10m_max[$i] >= 50 then "Strong wind" else empty end),
        (if $d.temperature_2m_max[$i] >= 35 then "Heat" else empty end),
        (if $d.temperature_2m_min[$i] <= -10 then "Cold" else empty end),
        (if $d.uv_index_max[$i] >= 8 then "High UV" else empty end)
      ]
    | if length > 0 then "  \($d.time[$i][5:10])  \(join(", "))" else empty end
  ' <<<"$1"
}

render_waybar() {
  local json=$1 air=$2
  local code temp feels humidity wind wind_dir day _time _rain uv aqi
  local icon desc daily_lines text alerts

  IFS=$'\t' read -r code temp feels humidity wind wind_dir day _time _rain uv aqi < <(current_data "$json" "$air")

  icon=$(icon_for "$code" "$day")
  desc=$(desc_for "$code")

  tooltip=$(printf '%s\nFeels %s°  Hum %s%%  Wind %s km/h %s\nAQI %s  UV %s' \
    "$desc" \
    "$(round "$feels")" \
    "$humidity" \
    "$(round "$wind")" \
    "$(compass "$wind_dir")" \
    "$(round "$aqi")" \
    "$(fmt_uv "$uv")")

  daily_lines=$(
    jq -r --argjson air "$air" '
      .daily as $d
      | ($air.hourly.time // []) as $at
      | ($air.hourly.european_aqi // []) as $aa
      | range(1; ([$d.time | length, 3] | min)) as $i
      | $d.time[$i] as $day
      | [$at | to_entries[] | select(.value[0:10] == $day) | .key] as $ai
      | (if ($ai | length) > 0 then ([$ai[] as $j | $aa[$j]] | max) else 0 end) as $aqi
      | [if $i == 1 then "Tomorrow" elif $i == 2 then "Day after" else "Day \($i)" end,
         $d.weather_code[$i], $d.temperature_2m_max[$i], $d.temperature_2m_min[$i],
         $d.precipitation_probability_max[$i], $aqi, $d.uv_index_max[$i]]
      | @tsv' <<<"$json" |
      while IFS=$'\t' read -r label d_code d_max d_min d_rp d_aqi d_uv; do
        printf '\n%s: %s %s°/%s°  Rain %s%%  AQI %s  UV %s' \
          "$label" "$(icon_for "$d_code" 1)" "$(round "$d_max")" "$(round "$d_min")" \
          "$(round "$d_rp")" "$(round "$d_aqi")" "$(fmt_uv "$d_uv")"
      done
  )

  [ -n "$daily_lines" ] && tooltip="$tooltip"$'\n'"$daily_lines"
  alerts=$(weather_alerts "$json")
  [ -n "$alerts" ] && tooltip="$tooltip"$'\n\nAlerts'$'\n'"$alerts"
  text="$icon $(round "$temp")°C"
  jq -cn --arg text "$text" --arg tooltip "$tooltip" '{text:$text, tooltip:$tooltip}'
}

render_tui() {
  local json=$1 air=$2 city=$3
  local code temp feels humidity wind wind_dir day now rain uv aqi
  local icon desc sun_rise sun_set alerts idx=0 label

  IFS=$'\t' read -r code temp feels humidity wind wind_dir day now rain uv aqi < <(current_data "$json" "$air")

  icon=$(icon_for "$code" "$day")
  desc=$(desc_for "$code")
  [ "$day" = 0 ] && desc="$desc at night"
  IFS=$'\t' read -r sun_rise sun_set < <(
    jq -r '.daily as $d
      | [if $d.sunrise[0] then $d.sunrise[0][11:16] else "—" end,
         if $d.sunset[0] then $d.sunset[0][11:16] else "—" end] | @tsv' <<<"$json"
  )

  printf '%s%s %s%s  %s%s%s\n' "$bold" "$icon" "$city" "$reset" "$dim" "${now:11:5}" "$reset"
  printf '%s%s%s\n' "$dim" "$(printf '─%.0s' {1..58})" "$reset"
  printf '  %s%s%s\n' "$bold" "$desc" "$reset"
  printf '  %s󰔏 %s°C   󰔄 feels %s°   󰖎 %s%%   󰖝 %s km/h %s%s\n' \
    "$dim" "$(round "$temp")" "$(round "$feels")" "$humidity" "$(round "$wind")" "$(compass "$wind_dir")" "$reset"
  printf '  %s󰖗 rain %s%%   AQI %s   UV %s%s\n' \
    "$dim" "$rain" "$(round "$aqi")" "$(fmt_uv "$uv")" "$reset"
  printf '  %sSunrise %s   Sunset %s%s\n\n' "$dim" "$sun_rise" "$sun_set" "$reset"

  printf '%sAlerts%s\n' "$dim" "$reset"
  alerts=$(weather_alerts "$json")
  printf '%s\n\n' "${alerts:-  None in the next 7 days}"

  printf '%sNext 24 hours%s\n' "$dim" "$reset"
  mapfile -t hourly_entries < <(
    while IFS=$'\t' read -r t h_temp h_rain h_code h_day; do
      temp_fmt=$(printf '%3s°' "$(round "$h_temp")")
      rain_fmt=$(printf '%3s%%' "$h_rain")
      printf '%s   %s%s   %s%s\n' "${t:11:5}" "$(icon_for "$h_code" "$h_day")" "$temp_fmt" "󰖗" "$rain_fmt"
    done < <(jq -r --arg t "${now:0:13}" '
      .hourly as $h
      | ($h.time | map(. >= $t) | index(true)) as $i
      | range(($i // 0); ([($i // 0) + 24, ($h.time | length)] | min)) as $j
      | [$h.time[$j], $h.temperature_2m[$j], $h.precipitation_probability[$j], $h.weather_code[$j], $h.is_day[$j]]
      | @tsv' <<<"$json")
  )
  local n=${#hourly_entries[@]}
  local first_count=$(( (n + 1) / 2 ))
  local i
  for ((i = 0; i < first_count; i++)); do
    printf '  %s' "${hourly_entries[i]}"
    if ((i + first_count < n)); then
      printf '        %s' "${hourly_entries[i + first_count]}"
    fi
    printf '\n'
  done

  printf '\n%s7-day forecast%s\n' "$dim" "$reset"
  while IFS=$'\t' read -r date d_code d_max d_min d_rain; do
    case "$idx" in
    0) label="Today" ;;
    1) label="Tomorrow" ;;
    *) label=$(date -d "$date" '+%a %d %b') ;;
    esac
    printf '  %-12s %s %3s° / %3s°   %s %3s%%\n' "$label" "$(icon_for "$d_code" 1)" "$(round "$d_max")" "$(round "$d_min")" "󰖗" "$d_rain"
    idx=$((idx + 1))
  done < <(jq -r '.daily as $d
    | [range(0; ([$d.time | length, 7] | min))] as $r
    | $r[] as $i
    | [$d.time[$i], $d.weather_code[$i], $d.temperature_2m_max[$i], $d.temperature_2m_min[$i], $d.precipitation_probability_max[$i]]
    | @tsv' <<<"$json")

  printf '\n%s[c] city  [a] auto  [r] refresh  [q] quit%s\n' "$dim" "$reset"
}

if [ "${1:-}" = "--popup" ]; then
  geo=$(resolve_location)
  if [ -n "$geo" ]; then
    IFS=$'\t' read -r lat lon city <<<"$geo"
    json=$(get_weather "$lat" "$lon") || json=""
  fi

  if [ -n "${json:-}" ]; then
    air=$(get_air "$lat" "$lon") || air='{}'
    content=$(render_tui "$json" "$air" "$city")
  else
    content=$'Weather unavailable.\n\n[c] city  [a] auto  [r] retry  [q] quit'
  fi

  content="${content%$'\n'}"
  plain=$(printf '%s\n' "$content" | gawk '{ gsub(/\033\[[0-9;]*m/, ""); print }')
  cols=$(printf '%s\n' "$plain" | LC_ALL=C.UTF-8 wc -L)
  rows=$(printf '%s' "$plain" | wc -l)
  exec foot -a foot-floating --window-size-chars="$((cols + 1))x$((rows + 2))" -e "$0" --tui
fi

if [ "${1:-}" = "--tui" ]; then
  trap 'printf "\033[?25h"' EXIT
  trap 'exit 130' INT TERM
  while true; do
    printf '\033[H\033[2J\033[?25l'
    geo=$(resolve_location)
    if [ -z "$geo" ]; then
      printf 'Weather location unavailable.\n\n[c] city  [a] auto  [r] retry  [q] quit\n'
    else
      IFS=$'\t' read -r lat lon city <<<"$geo"
      if json=$(get_weather "$lat" "$lon"); then
        air=$(get_air "$lat" "$lon") || air='{}'
        render_tui "$json" "$air" "$city"
      else
        printf 'Could not fetch weather for %s.\n\n[c] city  [a] auto  [r] retry  [q] quit\n' "$city"
      fi
    fi

    read -rsn1 key || exit 0
    if [ "$key" = $'\033' ]; then
      read -rsn2 -t 0.1 || true
      continue
    fi
    case "$key" in
    c | C)
      printf '\033[?25h\nCity: '
      read -r name || exit 0
      printf '\033[?25l'
      [ -n "$name" ] || continue
      if geo2=$(geocode "$name"); then
        IFS=$'\t' read -r nlat nlon nlabel <<<"$geo2"
        save_location manual "$nlat" "$nlon" "$nlabel"
        refresh_bar
      else
        printf '\nLocation not found: %s\n' "$name"
        read -rsn1 -p 'Press any key' || exit 0
      fi
      ;;
    a | A)
      rm -f "$auto_file"
      if geo2=$(auto_location) && [ -n "$geo2" ]; then
        save_location auto
        refresh_bar
      else
        printf '\nCould not detect location.\n'
        read -rsn1 -p 'Press any key' || exit 0
      fi
      ;;
    r | R) clear_cache; rm -f "$auto_file" ;;
    q | Q) exit 0 ;;
    esac
  done
fi

geo=$(resolve_location)
[ -n "$geo" ] || fallback
IFS=$'\t' read -r lat lon city <<<"$geo"
json=$(get_weather "$lat" "$lon") || fallback
air=$(get_air "$lat" "$lon") || air='{}'
output=$(render_waybar "$json" "$air") || fallback

mkdir -p "$cache_subdir"
printf '%s\n' "$output" >"$cache_file.$$" && mv "$cache_file.$$" "$cache_file"
printf '%s\n' "$output"
