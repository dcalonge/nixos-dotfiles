pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.services
import qs.widgets

Panel {
    id: root

    readonly property var w: Weather.forecast
    readonly property var now: Weather.now
    readonly property int hour: w ? Weather.hourIndex(w.hourly.time) : 0
    readonly property var aqiList: Weather.air?.hourly?.european_aqi ?? null
    readonly property real aqi: aqiList ? Number(aqiList[Weather.hourIndex(Weather.air?.hourly?.time)] ?? 0) : 0

    readonly property real weekMin: w ? Math.min(...w.daily.temperature_2m_min) : 0
    readonly property real weekMax: w ? Math.max(...w.daily.temperature_2m_max) : 1

    property bool editingLocation: false
    property var suggestions: []
    property int suggestionIndex: 0
    property int geocodeSeq: 0
    property var geocodeState: ({ alive: true })

    Component.onDestruction: root.geocodeState.alive = false

    readonly property var alerts: !w ? [] : w.daily.time.map((day, i) => {
        const d = w.daily;
        const found = [d.weather_code[i] >= 95 && "Thunderstorm", d.precipitation_sum[i] >= 20 && "Heavy rain", d.wind_speed_10m_max[i] >= 50 && "Strong wind", d.temperature_2m_max[i] >= 35 && "Heat", d.temperature_2m_min[i] <= -10 && "Cold", d.uv_index_max[i] >= 8 && "High UV"].filter(a => a);
        return found.length ? root.dayName(day, i) + ": " + found.join(", ") : "";
    }).filter(a => a)

    function dayName(day, i) {
        return i === 0 ? "Today" : i === 1 ? "Tomorrow" : new Date(day + "T12:00").toLocaleDateString(Qt.locale(), "ddd d");
    }

    function startEdit() {
        editingLocation = true;
        geocodeSeq++;
        suggestions = [];
        suggestionIndex = 0;
        cityInput.text = "";
        Qt.callLater(() => cityInput.forceActiveFocus());
    }

    function stopEdit() {
        editingLocation = false;
        geocodeSeq++;
        suggestions = [];
        geocodeDebounce.stop();
        root.forceActiveFocus();
    }

    function pickSuggestion(item) {
        if (!item)
            return;
        Weather.setCity(item.name);
        stopEdit();
    }

    heroVisible: false
    width: 460
    keys: [["Enter / e", "change location"], ["r", "refresh weather"]]
    Keys.onPressed: event => {
        if (editingLocation)
            return;
        if (event.key === Qt.Key_E || Theme.activates(event))
            startEdit();
        else if (event.key === Qt.Key_R)
            Weather.refresh(true);
        else
            return;
        event.accepted = true;
    }

    Component.onCompleted: Weather.refresh()

    Timer {
        id: geocodeDebounce
        interval: 280
        onTriggered: {
            const q = cityInput.text.trim();
            const seq = root.geocodeSeq;
            const state = root.geocodeState;
            if (q.length < 2) {
                root.suggestions = [];
                return;
            }
            Ui.exec(["curl", "-sf", "--max-time", "5", "https://geocoding-api.open-meteo.com/v1/search?count=5&language=en&format=json&name=" + encodeURIComponent(q)], text => {
                if (!state.alive || seq !== root.geocodeSeq || !root.editingLocation)
                    return;
                try {
                    const data = JSON.parse(text);
                    root.suggestions = (data.results ?? []).map(r => ({
                        name: r.name,
                        region: [r.admin1, r.country].filter(s => s).join(", ")
                    }));
                    root.suggestionIndex = 0;
                } catch (e) {
                    root.suggestions = [];
                }
            });
        }
    }

    Item {
        width: parent.width
        implicitHeight: Math.max(heroLeft.implicitHeight, heroRight.implicitHeight)

        Row {
            id: heroLeft
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 20

            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(Theme.scale(60), Math.ceil(inkWidth))
                height: Theme.scale(60)
                text: root.now ? Weather.icon(root.now.weather_code, root.now.is_day) : "󰖐"
                pixelSize: Theme.scaleText(52)
            }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Label {
                    id: bigTemp
                    text: root.now ? String(Math.round(root.now.temperature_2m)) : "—"
                    font.pixelSize: Theme.scaleText(48)
                    font.bold: true
                }

                Label {
                    visible: !!root.now
                    anchors.top: bigTemp.top
                    anchors.topMargin: 8
                    text: "°C"
                    font.pixelSize: Theme.fontDisplay
                    color: Theme.dim
                }
            }
        }

        Column {
            id: heroRight
            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
            }
            width: Math.max(200, statRow.implicitWidth)
            spacing: 10

            Item {
                width: parent.width
                height: Theme.scale(28)

                Item {
                    visible: !root.editingLocation
                    anchors {
                        left: parent.left
                        right: refreshControls.left
                        rightMargin: 6
                        top: parent.top
                        bottom: parent.bottom
                    }

                    Glyph {
                        id: pinGlyph
                        anchors {
                            left: parent.left
                            verticalCenter: parent.verticalCenter
                        }
                        width: 14
                        height: parent.height
                        text: "󰍎"
                        color: locationArea.containsMouse ? Theme.accent : Theme.dim
                        pixelSize: Theme.fontSubtitle
                    }

                    Label {
                        anchors {
                            left: pinGlyph.right
                            leftMargin: 6
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                        }
                        height: parent.height
                        text: (Weather.city || "Detecting location…").toUpperCase()
                        color: locationArea.containsMouse ? Theme.fg : Theme.dim
                        font.pixelSize: Theme.smallSize
                        font.bold: true
                        font.letterSpacing: 1.0
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: locationArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.startEdit()
                    }
                }

                Row {
                    id: refreshControls
                    visible: !root.editingLocation
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Spinner {
                        anchors.verticalCenter: parent.verticalCenter
                        running: Weather.busy
                    }

                    IconButton {
                        visible: !Weather.busy
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "󰑐"
                        fontSize: Theme.fontIconLarge
                        tip: "Refresh weather"
                        onClicked: Weather.refresh(true)
                    }
                }

                Row {
                    visible: root.editingLocation
                    anchors.fill: parent
                    spacing: 4

                    Input {
                        id: cityInput
                        width: parent.width - 2 * Theme.scale(24) - 8
                        height: Theme.scale(28)
                        framed: true
                        placeholder: "Search city…"
                        onTextChanged: if (root.editingLocation) {
                            root.geocodeSeq++;
                            geocodeDebounce.restart();
                        }
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                event.accepted = true;
                                if (root.suggestions.length > 0)
                                    root.pickSuggestion(root.suggestions[root.suggestionIndex]);
                                else if (text.trim()) {
                                    Weather.setCity(text.trim());
                                    root.stopEdit();
                                } else {
                                    Weather.useAuto();
                                    root.stopEdit();
                                }
                            } else if (event.key === Qt.Key_Escape) {
                                root.stopEdit();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Down && root.suggestions.length > 0) {
                                root.suggestionIndex = Math.min(root.suggestions.length - 1, root.suggestionIndex + 1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Up && root.suggestions.length > 0) {
                                root.suggestionIndex = Math.max(0, root.suggestionIndex - 1);
                                event.accepted = true;
                            }
                        }
                    }

                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "󰆤"
                        tip: "Use automatic location"
                        onClicked: {
                            Weather.useAuto();
                            root.stopEdit();
                        }
                    }

                    IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "󰅖"
                        tip: "Cancel"
                        onClicked: root.stopEdit()
                    }
                }
            }

            Row {
                id: statRow
                visible: !!root.now
                spacing: 22

                Column {
                    spacing: 2
                    Label {
                        text: "FEELS"
                        color: Theme.dim
                        font.pixelSize: Theme.fontCaption
                        font.letterSpacing: 1
                    }
                    Label {
                        text: root.now ? Math.round(root.now.apparent_temperature) + "°C" : "—"
                        font.pixelSize: Theme.fontSubtitle
                        font.bold: true
                    }
                }

                Column {
                    spacing: 2
                    Label {
                        text: "WIND"
                        color: Theme.dim
                        font.pixelSize: Theme.fontCaption
                        font.letterSpacing: 1
                    }
                    Label {
                        text: root.now ? Math.round(root.now.wind_speed_10m) + " km/h" : "—"
                        font.pixelSize: Theme.fontSubtitle
                        font.bold: true
                    }
                }

                Column {
                    spacing: 2
                    Label {
                        text: "HUMID"
                        color: Theme.dim
                        font.pixelSize: Theme.fontCaption
                        font.letterSpacing: 1
                    }
                    Label {
                        text: root.now ? root.now.relative_humidity_2m + "%" : "—"
                        font.pixelSize: Theme.fontSubtitle
                        font.bold: true
                    }
                }
            }
        }
    }

    Column {
        visible: root.editingLocation && root.suggestions.length > 0
        width: parent.width
        spacing: 2

        Repeater {
            model: root.suggestions

            Entry {
                required property var modelData
                required property int index

                width: parent.width
                height: 32
                glyph: "󰍎"
                iconSize: 13
                text: modelData.name
                detail: modelData.region
                selected: index === root.suggestionIndex
                onHoveredChanged: if (hovered)
                    root.suggestionIndex = index
                onClicked: root.pickSuggestion(modelData)
            }
        }
    }

    Item {
        visible: !!root.now
        width: parent.width
        height: 20

        Label {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: root.now ? `${Weather.describe(root.now.weather_code)}  ·  H ${Math.round(root.w.daily.temperature_2m_max[0])}°  L ${Math.round(root.w.daily.temperature_2m_min[0])}°` : ""
            color: Theme.dim
            font.pixelSize: Theme.smallSize
        }

        Label {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.now ? `UV ${Number(root.w.hourly.uv_index[root.hour] ?? 0).toFixed(1)} · AQI ${Math.round(root.aqi)} · 󰖜 ${root.w.daily.sunrise[0].slice(11, 16)} · 󰖛 ${root.w.daily.sunset[0].slice(11, 16)}` : ""
            color: Theme.dim
            font.pixelSize: Theme.fontCaption
        }
    }

    Repeater {
        model: root.alerts

        Rectangle {
            required property string modelData

            width: parent.width
            height: 28
            color: Theme.errorFill
            border.width: 1
            border.color: Theme.error

            Label {
                anchors {
                    left: parent.left
                    leftMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                text: "󰀪  " + parent.modelData
                color: Theme.error
                font.pixelSize: Theme.smallSize
                font.bold: true
            }
        }
    }

    Label {
        visible: !root.now
        text: Weather.error || "Loading forecast…"
        color: Weather.error ? Theme.error : Theme.dim
        font.pixelSize: Theme.smallSize
    }

    Separator {
        visible: !!root.w
    }

    Column {
        visible: !!root.w
        width: parent.width
        spacing: 8

        Heading {
            text: "Next 24 Hours"
            detail: root.now ? "Updated " + root.now.time.slice(11, 16) : ""
        }

        Row {
            width: parent.width

            Repeater {
                model: !root.w ? [] : [0, 3, 6, 9, 12, 15, 18, 21].map(k => root.hour + k).filter(j => j < root.w.hourly.time.length)

                Column {
                    required property int modelData
                    readonly property var h: root.w.hourly

                    width: parent.width / 8
                    spacing: 3

                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: parent.h.time[parent.modelData].slice(11, 13) + "h"
                        color: Theme.dim
                        font.pixelSize: Theme.fontCaption
                    }

                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: Weather.icon(parent.h.weather_code[parent.modelData], parent.h.is_day[parent.modelData])
                        font.pixelSize: Theme.fontIconLarge
                    }

                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: Math.round(parent.h.temperature_2m[parent.modelData]) + "°"
                        font.bold: true
                        font.pixelSize: Theme.smallSize
                    }

                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: parent.h.precipitation_probability[parent.modelData] + "%"
                        color: parent.h.precipitation_probability[parent.modelData] >= 40 ? Theme.accent : Theme.dim
                        font.pixelSize: Theme.fontCaption
                    }
                }
            }
        }
    }

    Separator {
        visible: !!root.w
    }

    Column {
        visible: !!root.w
        width: parent.width
        spacing: 4

        Heading {
            text: "7-Day Forecast"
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
                spacing: 8

                Label {
                    Layout.preferredWidth: 78
                    text: root.dayName(day.d.time[day.index], day.index)
                    font.pixelSize: Theme.smallSize
                    font.bold: day.index === 0
                }

                Label {
                    Layout.preferredWidth: 24
                    horizontalAlignment: Text.AlignHCenter
                    text: Weather.icon(day.d.weather_code[day.index])
                    font.pixelSize: Theme.fontTitle
                }

                Label {
                    Layout.preferredWidth: 36
                    text: day.d.precipitation_probability_max[day.index] + "%"
                    color: day.d.precipitation_probability_max[day.index] >= 40 ? Theme.accent : Theme.dim
                    font.pixelSize: Theme.fontCaption
                }

                Label {
                    Layout.preferredWidth: 32
                    horizontalAlignment: Text.AlignRight
                    text: Math.round(day.low) + "°"
                    color: Theme.dim
                    font.pixelSize: Theme.smallSize
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 5
                    radius: 2.5
                    color: Theme.separator

                    Rectangle {
                        x: parent.width * (day.low - root.weekMin) / day.span
                        width: Math.max(5, parent.width * (day.high - day.low) / day.span)
                        height: parent.height
                        radius: parent.radius
                        color: Theme.accent
                    }
                }

                Label {
                    Layout.preferredWidth: 32
                    text: Math.round(day.high) + "°"
                    font.pixelSize: Theme.smallSize
                    font.bold: true
                }
            }
        }
    }

    Label {
        visible: !!root.now && !!Weather.error
        width: parent.width
        text: Weather.error
        color: Theme.error
        font.pixelSize: Theme.smallSize
        wrapMode: Text.Wrap
    }
}
