pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

// Open-Meteo forecast and air quality for a chosen city, or for the IP's location.
// Refreshed on events, not a timer: at start, when we come online, on each new
// hour (the forecast's resolution) and when the weather menu opens.
Singleton {
    id: root

    property var forecast: null
    property var air: null
    property string city: ""
    property string error: ""
    property real fetchedAt: 0
    readonly property bool online: Networking.devices.values.some(d => d.connected)

    readonly property var now: forecast?.current ?? null
    readonly property string text: now ? icon(now.weather_code, now.is_day) + " " + Math.round(now.temperature_2m) + "°C" : "󰖐 --°C"

    function icon(code, day) {
        const night = day === 0;
        if (code <= 1)
            return night ? "󰖔" : "󰖙";
        if (code === 2)
            return night ? "󰼱" : "󰖕";
        if (code === 3)
            return "󰖐";
        if (code === 45 || code === 48)
            return "󰖑";
        if ([51, 53, 55, 61, 80].includes(code))
            return night ? "󰼳" : "󰖗";
        if ([63, 65, 81, 82].includes(code))
            return "󰖗";
        if ([71, 73, 75, 77, 85, 86].includes(code))
            return "󰖘";
        if ([56, 57, 66, 67].includes(code))
            return "󰙿";
        if ([95, 96, 99].includes(code))
            return "󰙾";
        return "󰨹";
    }

    function describe(code) {
        const names = {
            0: "Clear sky",
            1: "Mainly clear",
            2: "Partly cloudy",
            3: "Overcast",
            45: "Fog",
            48: "Fog",
            51: "Drizzle",
            53: "Drizzle",
            55: "Drizzle",
            56: "Freezing drizzle",
            57: "Freezing drizzle",
            61: "Rain",
            63: "Rain",
            65: "Rain",
            66: "Freezing rain",
            67: "Freezing rain",
            71: "Snow",
            73: "Snow",
            75: "Snow",
            77: "Snow grains",
            80: "Rain showers",
            81: "Rain showers",
            82: "Rain showers",
            85: "Snow showers",
            86: "Snow showers",
            95: "Thunderstorm",
            96: "Thunderstorm with hail",
            99: "Thunderstorm with hail"
        };
        return names[code] ?? "Unknown";
    }

    function compass(degrees) {
        return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][Math.round(degrees / 45) % 8];
    }

    // Index of the current hour in an hourly time series.
    function hourIndex(times) {
        const hour = now.time.slice(0, 13);
        return Math.max(0, (times ?? []).findIndex(t => t >= hour));
    }

    function get(url, done) {
        const request = curl.createObject(root, {
            command: ["curl", "-sf", "--max-time", "10", url]
        });
        request.done = done;
        request.running = true;
    }

    function place(name, country) {
        return [name, country].filter(s => s).join(", ");
    }

    function load(lat, lon, label) {
        const at = `latitude=${lat}&longitude=${lon}&timezone=auto&forecast_days=7`;
        get(`https://api.open-meteo.com/v1/forecast?${at}&current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,wind_direction_10m,weather_code,is_day&hourly=temperature_2m,precipitation_probability,weather_code,is_day,uv_index&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum,wind_speed_10m_max,uv_index_max,sunrise,sunset`, json => {
            // Keeps the last forecast when offline
            if (!json) {
                root.error = "Could not fetch weather for " + label;
                return;
            }
            root.forecast = json;
            root.city = label;
            root.error = "";
            root.fetchedAt = Date.now();
        });
        get(`https://air-quality-api.open-meteo.com/v1/air-quality?${at}&hourly=european_aqi`, json => {
            if (json)
                root.air = json;
        });
    }

    function locate() {
        get("https://ipwho.is/", json => {
            if (json?.latitude === undefined)
                root.error = "Location unavailable";
            else
                load(json.latitude, json.longitude, place(json.city, json.country));
        });
    }

    function refresh() {
        // Several events can arrive together (start, online, new hour)
        if (Date.now() - fetchedAt < 60 * 1000)
            return;
        let saved = null;
        try {
            saved = JSON.parse(location.text());
        } catch (e) {}
        if (saved?.lat !== undefined)
            load(saved.lat, saved.lon, saved.label);
        else
            locate();
    }

    function setCity(name) {
        get("https://geocoding-api.open-meteo.com/v1/search?count=1&language=en&format=json&name=" + encodeURIComponent(name), json => {
            const found = json?.results?.[0];
            if (!found) {
                root.error = "Location not found: " + name;
                return;
            }
            const label = place(found.name, found.country);
            location.setText(JSON.stringify({
                lat: found.latitude,
                lon: found.longitude,
                label
            }));
            load(found.latitude, found.longitude, label);
        });
    }

    function useAuto() {
        location.setText("{}");
        locate();
    }

    // { lat, lon, label } of a city set in the weather menu; empty means auto
    FileView {
        id: location
        path: Quickshell.statePath("weather-location.json")
        printErrors: false
        onLoaded: root.refresh()
        onLoadFailed: root.refresh()
    }

    Component {
        id: curl

        Process {
            id: request

            property var done

            stdout: StdioCollector {
                onStreamFinished: {
                    let json = null;
                    try {
                        json = JSON.parse(text);
                    } catch (e) {}
                    request.done(json);
                    request.destroy();
                }
            }
        }
    }

    onOnlineChanged: if (online)
        refresh()

    SystemClock {
        precision: SystemClock.Hours
        onHoursChanged: root.refresh()
    }
}
