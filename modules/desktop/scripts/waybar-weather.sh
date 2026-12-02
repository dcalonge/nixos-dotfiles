
location="${1:-}"

cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}"
cache_file="$cache_dir/waybar-weather.json"
location_file="$cache_dir/waybar-weather-location"

# The API or the network can fail; keep the last good reading on screen
# instead of rendering an empty module.
fallback() {
  [ -s "$cache_file" ] && cat "$cache_file" && exit 0
  printf '{"text":"󰖐 --°C","tooltip":"Weather unavailable"}\n'
  exit 0
}

# -----------------------------
# LOCATION (IP by default, or a place name passed as the first argument)
# -----------------------------
geo=""
if [ -n "$location" ]; then
  geo=$(
    curl -fsS --max-time 5 --get \
      --data-urlencode "name=$location" \
      --data "count=1&language=en&format=json" \
      https://geocoding-api.open-meteo.com/v1/search 2>/dev/null |
      jq -er '.results[0] | [.latitude, .longitude, .name] | @tsv'
  ) || geo=""
elif [ ! -s "$location_file" ] || [ -n "$(find "$location_file" -mmin +1440 2>/dev/null)" ]; then
  geo=$(
    curl -fsS --max-time 5 https://ipwho.is/ 2>/dev/null |
      jq -er 'select(.success) | [.latitude, .longitude, .city] | @tsv'
  ) || geo=""
fi

if [ -n "$geo" ] && [ -z "$location" ]; then
  mkdir -p "$cache_dir"
  printf '%s\n' "$geo" >"$location_file.tmp" && mv "$location_file.tmp" "$location_file"
fi

[ -n "$geo" ] || geo=$(cat "$location_file" 2>/dev/null) || fallback

OLDIFS=$IFS
IFS=$(printf '\t')
set -- $geo
IFS=$OLDIFS

lat=$1
lon=$2
city=$3

url="https://api.open-meteo.com/v1/forecast?latitude=${lat}&longitude=${lon}&current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code&hourly=temperature_2m,precipitation_probability,weather_code&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset&timezone=auto&forecast_days=3"

weather_json=$(
  curl -fsS --max-time 5 --retry 5 --retry-delay 3 --retry-all-errors "$url" 2>/dev/null
) || fallback

# -----------------------------
# CURRENT CONDITIONS + DAY / NIGHT
# -----------------------------
weather_data=$(
  printf '%s\n' "$weather_json" |
    jq -er '
      [
        .current.time,
        .current.weather_code,
        .current.temperature_2m,
        .current.apparent_temperature,
        .current.relative_humidity_2m,
        .current.wind_speed_10m,
        .daily.sunrise[0],
        .daily.sunset[0]
      ]
      | @tsv
    '
) || fallback

OLDIFS=$IFS
IFS=$(printf '\t')
set -- $weather_data
IFS=$OLDIFS

current_time=$1
weather_code=$2
temp_c=$(printf '%.0f' "$3")
feels_like=$(printf '%.0f' "$4")
humidity=$5
wind_kmph=$(printf '%.0f' "$6")
sunrise=$7
sunset=$8

# ISO local timestamps from the same timezone compare correctly as strings.
if [[ "$current_time" < "$sunrise" ]] || [[ ! "$current_time" < "$sunset" ]]; then
  night=true
else
  night=false
fi

# -----------------------------
# ICON MAP
# -----------------------------
get_icon() {
  code=$1

  case "$code" in
  0 | 1)
    [ "$night" = true ] && echo "" || echo ""
    ;;
  2)
    [ "$night" = true ] && echo "" || echo ""
    ;;
  3)
    echo ""
    ;;
  45 | 48)
    echo ""
    ;;
  51 | 53 | 55 | 61 | 80)
    [ "$night" = true ] && echo "" || echo ""
    ;;
  71 | 73 | 75 | 77 | 85 | 86)
    [ "$night" = true ] && echo "" || echo ""
    ;;
  56 | 57 | 66 | 67)
    echo ""
    ;;
  95 | 96 | 99)
    echo ""
    ;;
  63 | 65 | 81 | 82)
    echo ""
    ;;
  *)
    echo ""
    ;;
  esac
}
# WMO codes carry no text, so map them to a short label for the tooltip.
get_desc() {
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


description=$(get_desc "$weather_code")
if [ "$night" = true ]; then
  description="$description at night"
fi
icon=$(get_icon "$weather_code")

# -----------------------------
# HOURLY FORECAST
# -----------------------------
hourly_forecast=$(
  printf '%s\n' "$weather_json" |
    jq -r --arg now "$current_time" '
      [.hourly.time, .hourly.temperature_2m, .hourly.precipitation_probability, .hourly.weather_code]
      | transpose[] | select(.[0] >= $now) | @tsv
    ' |
    while IFS="$(printf '\t')" read -r t temp rain code; do
      hicon=$(get_icon "$code")

      printf ' - %s:00  %s %s°C   %s%%\n' \
        "${t:11:2}" "$hicon" "$(printf '%.0f' "$temp")" "$rain"
    done | head -n 6
)

# -----------------------------
# DAILY FORECAST
# -----------------------------
daily_forecast=$(
  printf '%s\n' "$weather_json" |
    jq -r '
      [.daily.time, .daily.weather_code, .daily.temperature_2m_max, .daily.temperature_2m_min]
      | transpose[] | @tsv
    ' |
    while IFS="$(printf '\t')" read -r date code max min; do
      dow=$(date -d "$date" '+%a' 2>/dev/null || echo "")
      pretty_date=$(date -d "$date" '+%d %b' 2>/dev/null || echo "$date")
      dicon=$(get_icon "$code")
      printf ' - %s %s  %s %s°/%s°\n' \
        "$dow" "$pretty_date" "$dicon" "$(printf '%.0f' "$max")" "$(printf '%.0f' "$min")"
    done
)

# -----------------------------
# TOOLTIP
# -----------------------------
tooltip=$(printf '%s\n  Temperature: %s\n  Feels like: %s°C\n  Humidity: %s%%\n  Wind: %s km/h\n\nNext Hours:\n%s\n\nForecast:\n%s' \
  "$description ($city)" \
  "$temp_c°C" \
  "$feels_like" \
  "$humidity" \
  "$wind_kmph" \
  "$hourly_forecast" \
  "$daily_forecast")

tooltip_json=$(printf '%s' "$tooltip" | jq -Rs .)

# -----------------------------
# WAYBAR OUTPUT
# -----------------------------
output=$(printf '{"text":"%s %s°C","tooltip":%s}' \
  "$icon" "$temp_c" "$tooltip_json")

mkdir -p "$(dirname "$cache_file")"
printf '%s\n' "$output" >"$cache_file.tmp" && mv "$cache_file.tmp" "$cache_file"

printf '%s\n' "$output"
