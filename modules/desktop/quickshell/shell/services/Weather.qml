pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var forecast: null
    property var air: null
    property string city: ""
    property string error: ""
    property real fetchedAt: 0
    property int pending: 0
    property int seq: 0
    readonly property bool busy: pending > 0
    readonly property bool online: Ui.hasActiveNetwork

    readonly property var now: forecast?.current ?? null

    readonly property var codes: ({
            0: ["󰖙", "󰖔", "Clear sky"],
            1: ["󰖙", "󰖔", "Mainly clear"],
            2: ["󰖕", "󰼱", "Partly cloudy"],
            3: ["󰖐", "󰖐", "Overcast"],
            45: ["󰖑", "󰖑", "Fog"],
            48: ["󰖑", "󰖑", "Fog"],
            51: ["󰖗", "󰼳", "Drizzle"],
            53: ["󰖗", "󰼳", "Drizzle"],
            55: ["󰖗", "󰼳", "Drizzle"],
            56: ["󰙿", "󰙿", "Freezing drizzle"],
            57: ["󰙿", "󰙿", "Freezing drizzle"],
            61: ["󰖗", "󰼳", "Rain"],
            63: ["󰖗", "󰖗", "Rain"],
            65: ["󰖗", "󰖗", "Rain"],
            66: ["󰙿", "󰙿", "Freezing rain"],
            67: ["󰙿", "󰙿", "Freezing rain"],
            71: ["󰖘", "󰖘", "Snow"],
            73: ["󰖘", "󰖘", "Snow"],
            75: ["󰖘", "󰖘", "Snow"],
            77: ["󰖘", "󰖘", "Snow grains"],
            80: ["󰖗", "󰼳", "Rain showers"],
            81: ["󰖗", "󰖗", "Rain showers"],
            82: ["󰖗", "󰖗", "Rain showers"],
            85: ["󰖘", "󰖘", "Snow showers"],
            86: ["󰖘", "󰖘", "Snow showers"],
            95: ["󰙾", "󰙾", "Thunderstorm"],
            96: ["󰙾", "󰙾", "Thunderstorm with hail"],
            99: ["󰙾", "󰙾", "Thunderstorm with hail"]
        })

    function icon(code, day) {
        return codes[code]?.[day === 0 ? 1 : 0] ?? "󰨹";
    }

    function describe(code) {
        return codes[code]?.[2] ?? "Unknown";
    }

    function compass(degrees) {
        return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][Math.round(degrees / 45) % 8];
    }

    function hourIndex(times) {
        const list = times ?? [];
        if (!list.length || !now?.time)
            return 0;
        const hour = now.time.slice(0, 13);
        const index = list.findIndex(t => t >= hour);
        return index < 0 ? list.length - 1 : index;
    }

    function get(url, done) {
        pending++;
        Ui.exec(["curl", "-sf", "--max-time", "10", url], text => {
            pending--;
            let json = null;
            try {
                json = JSON.parse(text);
            } catch (e) {}
            done(json);
        });
    }

    function place(name, country) {
        return [name, country].filter(s => s).join(", ");
    }

    function load(lat, lon, label, id) {
        if (id === undefined)
            id = ++seq;
        else if (id !== seq)
            return;
        air = null;
        let airData = null;
        let forecastReady = false;
        const at = `latitude=${lat}&longitude=${lon}&timezone=auto&forecast_days=7`;
        get(`https://api.open-meteo.com/v1/forecast?${at}&current=temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,wind_direction_10m,weather_code,is_day&hourly=temperature_2m,precipitation_probability,weather_code,is_day,uv_index&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum,wind_speed_10m_max,uv_index_max,sunrise,sunset`, json => {
            if (id !== seq)
                return;
            if (!json) {
                air = null;
                error = "Could not fetch weather for " + label;
                return;
            }
            forecast = json;
            city = label;
            error = "";
            fetchedAt = Date.now();
            forecastReady = true;
            if (airData)
                air = airData;
        });
        get(`https://air-quality-api.open-meteo.com/v1/air-quality?${at}&hourly=european_aqi`, json => {
            if (id !== seq)
                return;
            airData = json ?? null;
            if (forecastReady)
                air = airData;
        });
    }

    function locate() {
        const id = ++seq;
        air = null;
        get("https://ipwho.is/", json => {
            if (id !== seq)
                return;
            if (json?.latitude === undefined) {
                error = "Location unavailable";
                air = null;
            } else {
                load(json.latitude, json.longitude, place(json.city, json.country), id);
            }
        });
    }

    function refresh(force) {
        if (!force && Date.now() - fetchedAt < 60 * 1000)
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
        const id = ++seq;
        air = null;
        get("https://geocoding-api.open-meteo.com/v1/search?count=1&language=en&format=json&name=" + encodeURIComponent(name), json => {
            if (id !== seq)
                return;
            const found = json?.results?.[0];
            if (!found) {
                error = "Location not found: " + name;
                air = null;
                return;
            }
            const label = place(found.name, found.country);
            location.setText(JSON.stringify({
                lat: found.latitude,
                lon: found.longitude,
                label
            }));
            load(found.latitude, found.longitude, label, id);
        });
    }

    function useAuto() {
        location.setText("{}");
        locate();
    }

    FileView {
        id: location
        path: Quickshell.statePath("weather-location.json")
        printErrors: false
        onLoaded: root.refresh()
        onLoadFailed: root.refresh()
    }

    onOnlineChanged: if (online)
        refresh()

    SystemClock {
        precision: SystemClock.Hours
        onHoursChanged: root.refresh()
    }
}
