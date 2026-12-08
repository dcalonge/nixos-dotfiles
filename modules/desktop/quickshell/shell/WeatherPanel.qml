import QtQuick
import QtQuick.Layouts

Panel {
    id: root

    readonly property var w: Weather.forecast
    readonly property var now: Weather.now
    readonly property int hour: w ? Weather.hourIndex(w.hourly.time) : 0
    readonly property real aqi: Weather.air ? Weather.air.hourly.european_aqi[Weather.hourIndex(Weather.air.hourly.time)] ?? 0 : 0

    readonly property real weekMin: w ? Math.min(...w.daily.temperature_2m_min) : 0
    readonly property real weekMax: w ? Math.max(...w.daily.temperature_2m_max) : 1

    // ponytail: thresholds, not official alerts; Open-Meteo has no alert feed
    readonly property var alerts: !w ? [] : w.daily.time.map((day, i) => {
        const d = w.daily;
        const found = [d.weather_code[i] >= 95 && "Thunderstorm", d.precipitation_sum[i] >= 20 && "Heavy rain", d.wind_speed_10m_max[i] >= 50 && "Strong wind", d.temperature_2m_max[i] >= 35 && "Heat", d.temperature_2m_min[i] <= -10 && "Cold", d.uv_index_max[i] >= 8 && "High UV"].filter(a => a);
        return found.length ? root.dayName(day, i) + ": " + found.join(", ") : "";
    }).filter(a => a)

    function dayName(day, i) {
        return i === 0 ? "Today" : i === 1 ? "Tomorrow" : new Date(day + "T12:00").toLocaleDateString(Qt.locale(), "ddd d");
    }

    icon: now ? Weather.icon(now.weather_code, now.is_day) : "󰖐"
    title: Weather.city || "Weather"
    width: 420
    actions: [
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: root.now ? "at " + root.now.time.slice(11, 16) : ""
            color: Theme.dim
            font.pixelSize: Theme.smallSize
        },
        Spinner {
            anchors.verticalCenter: parent.verticalCenter
            running: Weather.busy
        },
        Action {
            visible: !Weather.busy
            flat: true
            text: "󰑓"
            onClicked: Weather.refresh(true)
        }
    ]

    Component.onCompleted: {
        Weather.refresh();
        city.forceActiveFocus();
    }

    Label {
        visible: !root.now
        text: Weather.error || "Loading…"
        color: Theme.dim
    }

    Row {
        visible: !!root.now
        spacing: Theme.pad

        Label {
            text: root.now ? Weather.icon(root.now.weather_code, root.now.is_day) : ""
            font.pixelSize: 44
            height: 60
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter

            Label {
                text: root.now ? Math.round(root.now.temperature_2m) + "°" : ""
                font.pixelSize: 30
                font.bold: true
            }

            Label {
                text: root.now ? Weather.describe(root.now.weather_code) + "  ·  " + Math.round(root.w.daily.temperature_2m_max[0]) + "° / " + Math.round(root.w.daily.temperature_2m_min[0]) + "°" : ""
                color: Theme.dim
            }
        }
    }

    Grid {
        visible: !!root.now
        width: parent.width
        columns: 2
        rowSpacing: 4

        Repeater {
            model: !root.now ? [] : [`󰔄  Feels ${Math.round(root.now.apparent_temperature)}°`, `󰖎  Humidity ${root.now.relative_humidity_2m}%`, `󰖝  Wind ${Math.round(root.now.wind_speed_10m)} km/h ${Weather.compass(root.now.wind_direction_10m)}`, `󰖗  Rain ${root.w.hourly.precipitation_probability[root.hour]}%`, `󰖨  UV ${Number(root.w.hourly.uv_index[root.hour].toFixed(1))}`, `󰌪  AQI ${Math.round(root.aqi)}`, `󰖜  Sunrise ${root.w.daily.sunrise[0].slice(11, 16)}`, `󰖛  Sunset ${root.w.daily.sunset[0].slice(11, 16)}`]

            Label {
                required property string modelData

                width: parent.width / 2
                text: modelData
            }
        }
    }

    Repeater {
        model: root.alerts

        Label {
            required property string modelData

            text: "󰀪  " + modelData
            color: Theme.error
        }
    }

    Label {
        visible: !!root.w
        topPadding: Theme.pad / 2
        text: "Next 24 hours"
        color: Theme.dim
        font.pixelSize: Theme.fontSize + 1
    }

    // Every third hour, so the day fits without scrolling
    Row {
        visible: !!root.w

        Repeater {
            model: !root.w ? [] : [0, 3, 6, 9, 12, 15, 18, 21].map(k => root.hour + k).filter(j => j < root.w.hourly.time.length)

            Column {
                required property int modelData
                readonly property var h: root.w.hourly

                width: (root.width - 2 * Theme.pad) / 8

                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: parent.h.time[parent.modelData].slice(11, 13)
                    color: Theme.dim
                    font.pixelSize: Theme.smallSize
                }

                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Weather.icon(parent.h.weather_code[parent.modelData], parent.h.is_day[parent.modelData])
                    font.pixelSize: 18
                }

                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Math.round(parent.h.temperature_2m[parent.modelData]) + "°"
                }

                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: parent.h.precipitation_probability[parent.modelData] + "%"
                    color: Theme.dim
                    font.pixelSize: Theme.smallSize
                }
            }
        }
    }

    Label {
        visible: !!root.w
        topPadding: Theme.pad / 2
        text: "7 days"
        color: Theme.dim
        font.pixelSize: Theme.fontSize + 1
    }

    Repeater {
        model: root.w ? root.w.daily.time.length : 0

        RowLayout {
            id: day

            required property int index
            readonly property var d: root.w.daily
            readonly property real low: d.temperature_2m_min[index]
            readonly property real high: d.temperature_2m_max[index]
            readonly property real span: Math.max(1, root.weekMax - root.weekMin)

            width: parent.width
            height: 26
            spacing: Theme.pad / 2

            Label {
                Layout.preferredWidth: 80
                text: root.dayName(day.d.time[day.index], day.index)
            }

            Label {
                Layout.preferredWidth: 24
                text: Weather.icon(day.d.weather_code[day.index])
            }

            Label {
                Layout.preferredWidth: 40
                text: day.d.precipitation_probability_max[day.index] + "%"
                color: Theme.dim
                font.pixelSize: Theme.smallSize
            }

            Label {
                Layout.preferredWidth: 32
                horizontalAlignment: Text.AlignRight
                text: Math.round(day.low) + "°"
                color: Theme.dim
            }

            Rectangle {
                Layout.fillWidth: true
                height: 4
                color: Theme.sel

                Rectangle {
                    x: parent.width * (day.low - root.weekMin) / day.span
                    width: Math.max(4, parent.width * (day.high - day.low) / day.span)
                    height: parent.height
                    color: Theme.accent
                }
            }

            Label {
                Layout.preferredWidth: 32
                text: Math.round(day.high) + "°"
            }
        }
    }

    Label {
        visible: !!root.now && !!Weather.error
        width: parent.width
        text: Weather.error
        color: Theme.error
        wrapMode: Text.Wrap
    }

    Input {
        id: city
        width: parent.width
        framed: true
        prompt: "󰍎  "
        placeholder: "City (empty for automatic)"
        onAccepted: {
            if (text)
                Weather.setCity(text);
            else
                Weather.useAuto();
            text = "";
        }
    }
}
