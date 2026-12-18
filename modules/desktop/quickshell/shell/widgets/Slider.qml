import QtQuick
import qs.services

Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 1
    property real stepSize: 0
    property bool dragging: false
    property real liveValue: value

    readonly property real range: Math.max(0.0001, to - from)
    readonly property real fraction: Theme.clamp((liveValue - from) / range, 0, 1)
    readonly property int trackHeight: 4
    readonly property int knobSize: 14
    readonly property bool hot: area.containsMouse || dragging
    property bool segmented: stepSize > 0
    readonly property int segments: segmented ? Math.max(1, Math.round(range / stepSize)) : 0
    readonly property real segmentGap: segments > 60 ? 1 : 2

    onValueChanged: if (!dragging)
        liveValue = value

    signal moved(real value)
    signal rightClicked

    implicitHeight: 24

    function clampAndSnap(raw) {
        const snapped = stepSize ? Math.round(raw / stepSize) * stepSize : raw;
        return Theme.clamp(Number(snapped.toFixed(6)), from, to);
    }

    function valueAt(x) {
        if (trackRect.width <= 0)
            return from;
        const f = Theme.clamp((x - trackRect.x) / trackRect.width, 0, 1);
        return clampAndSnap(from + f * range);
    }

    Rectangle {
        id: trackRect
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.knobSize / 2
        anchors.rightMargin: root.knobSize / 2
        readonly property real segGap: root.segments > 0 && width / root.segments < 3 ? 0 : root.segmentGap
        height: root.trackHeight
        radius: height / 2
        color: root.segments > 0 ? "transparent" : Theme.selectedFill

        Rectangle {
            visible: root.segments === 0
            width: parent.width * root.fraction
            height: parent.height
            radius: parent.radius
            color: Theme.fg

            Behavior on width {
                enabled: !root.dragging
                NumberAnimation {
                    duration: Theme.animNormal
                    easing.type: Easing.OutCubic
                }
            }
        }

        Repeater {
            model: root.segments

            Rectangle {
                required property int index
                readonly property real segmentWidth: Math.max(0, (trackRect.width - trackRect.segGap * (root.segments - 1)) / root.segments)
                x: index * (segmentWidth + trackRect.segGap)
                width: segmentWidth
                height: trackRect.height
                color: index < Math.round(root.fraction * root.segments) ? Theme.fg : Theme.selectedFill
            }
        }
    }

    Rectangle {
        id: knob
        width: root.knobSize
        height: root.knobSize
        radius: width / 2
        color: Theme.fg
        border.color: Theme.bg
        border.width: 2
        anchors.verticalCenter: trackRect.verticalCenter
        x: trackRect.x + trackRect.width * root.fraction - width / 2
        scale: root.hot ? 1.15 : 1.0

        Behavior on x {
            enabled: !root.dragging
            NumberAnimation {
                duration: Theme.animNormal
                easing.type: Easing.OutCubic
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: 110
                easing.type: Easing.OutCubic
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: mouse => {
            if (mouse.button !== Qt.LeftButton)
                return;
            root.dragging = true;
            const v = root.valueAt(mouse.x);
            root.liveValue = v;
            root.moved(v);
        }
        onPositionChanged: mouse => {
            if (!root.dragging)
                return;
            const v = root.valueAt(mouse.x);
            root.liveValue = v;
            root.moved(v);
        }
        onReleased: mouse => {
            if (mouse.button !== Qt.LeftButton)
                return;
            root.dragging = false;
            root.liveValue = root.value;
        }
        onCanceled: {
            if (!root.dragging)
                return;
            root.dragging = false;
            root.liveValue = root.value;
        }
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.rightClicked();
        }
        onWheel: wheel => {
            const step = Theme.wheelStep(wheel);
            if (!step)
                return;
            const v = root.clampAndSnap(root.liveValue + step * (root.stepSize || 0.05));
            root.liveValue = v;
            root.moved(v);
        }
    }
}
