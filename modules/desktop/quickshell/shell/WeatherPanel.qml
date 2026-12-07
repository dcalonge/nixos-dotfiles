import QtQuick

// The old weather popup: now, alerts, next 24 hours and 7 days. Type a city and
// press Enter to pin it; Enter on an empty line goes back to the IP's location.
Column {
    id: root

    readonly property var w: Weather.forecast
    readonly property var now: Weather.now

    function pad(value, width) {
        return String(Math.round(value)).padStart(width);
    }

    readonly property string current: {
        if (!now)
            return Weather.error || "Loading…";
        const i = Weather.hourIndex(w.hourly.time);
        const aqi = Weather.air ? Weather.air.hourly.european_aqi[Weather.hourIndex(Weather.air.hourly.time)] : 0;
        return [Weather.describe(now.weather_code) + (now.is_day === 0 ? " at night" : ""), `󰔏 ${Math.round(now.temperature_2m)}°C   󰔄 feels ${Math.round(now.apparent_temperature)}°   󰖎 ${now.relative_humidity_2m}%   󰖝 ${Math.round(now.wind_speed_10m)} km/h ${Weather.compass(now.wind_direction_10m)}`, `󰖗 rain ${w.hourly.precipitation_probability[i]}%   AQI ${Math.round(aqi ?? 0)}   UV ${Number(w.hourly.uv_index[i].toFixed(1))}`, `Sunrise ${w.daily.sunrise[0].slice(11, 16)}   Sunset ${w.daily.sunset[0].slice(11, 16)}`].join("\n");
    }

    // ponytail: thresholds, not official alerts; Open-Meteo has no alert feed
    readonly property string alerts: {
        if (!w)
            return "";
        const d = w.daily;
        const lines = d.time.map((day, i) => {
            const found = [d.weather_code[i] >= 95 && "Thunderstorm", d.precipitation_sum[i] >= 20 && "Heavy rain", d.wind_speed_10m_max[i] >= 50 && "Strong wind", d.temperature_2m_max[i] >= 35 && "Heat", d.temperature_2m_min[i] <= -10 && "Cold", d.uv_index_max[i] >= 8 && "High UV"].filter(a => a);
            return found.length ? day.slice(5, 10) + "  " + found.join(", ") : "";
        }).filter(line => line);
        return lines.join("\n") || "None in the next 7 days";
    }

    readonly property string hours: {
        if (!w)
            return "";
        const h = w.hourly;
        const start = Weather.hourIndex(h.time);
        const cells = [];
        for (let j = start; j < Math.min(start + 24, h.time.length); j++)
            cells.push(`${h.time[j].slice(11, 16)}   ${Weather.icon(h.weather_code[j], h.is_day[j])}${pad(h.temperature_2m[j], 3)}°   󰖗${pad(h.precipitation_probability[j], 3)}%`);
        const half = Math.ceil(cells.length / 2);
        return cells.slice(0, half).map((cell, k) => cells[k + half] ? cell + "        " + cells[k + half] : cell).join("\n");
    }

    readonly property string days: {
        if (!w)
            return "";
        const d = w.daily;
        return d.time.map((day, i) => {
            const label = i === 0 ? "Today" : i === 1 ? "Tomorrow" : new Date(day + "T12:00").toLocaleDateString(Qt.locale(), "ddd dd MMM");
            return `${label.padEnd(12)} ${Weather.icon(d.weather_code[i])} ${pad(d.temperature_2m_max[i], 3)}° / ${pad(d.temperature_2m_min[i], 3)}°   󰖗 ${pad(d.precipitation_probability_max[i], 3)}%`;
        }).join("\n");
    }

    width: Math.max(Theme.menuWidth, sections.implicitWidth + 2 * Theme.pad)
    Component.onCompleted: Weather.refresh()

    Column {
        id: sections
        x: Theme.pad
        topPadding: Theme.pad
        bottomPadding: Theme.pad
        spacing: 4

        Label {
            text: (root.now ? Weather.icon(root.now.weather_code, root.now.is_day) + " " : "") + Weather.city + (root.now ? "  " + root.now.time.slice(11, 16) : "")
            font.bold: true
        }

        Repeater {
            model: root.w ? [["", root.current], ["Alerts", root.alerts], ["Next 24 hours", root.hours], ["7-day forecast", root.days]] : [["", root.current]]

            Column {
                required property var modelData

                topPadding: modelData[0] ? Theme.pad : 0

                Label {
                    visible: !!parent.modelData[0]
                    text: parent.modelData[0]
                    color: Theme.dim
                }

                Label {
                    text: parent.modelData[1]
                }
            }
        }
    }

    Input {
        width: parent.width
        focus: true
        prompt: "city: "
        placeholder: "Enter for automatic location"
        onAccepted: {
            if (text)
                Weather.setCity(text);
            else
                Weather.useAuto();
            text = "";
        }
    }
}
