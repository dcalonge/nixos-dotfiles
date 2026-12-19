import QtQuick
import qs.services

Canvas {
    id: root

    property var points: []
    property var mirrorPoints: null
    property color lineColor: Theme.accent
    property color mirrorLineColor: lineColor
    property color fillColor: Theme.alpha(lineColor, 0.14)
    property color mirrorFillColor: Theme.alpha(mirrorLineColor, 0.14)
    property color gridColor: Theme.separator
    property var gridLevels: []
    property bool dashed: false
    property real lineWidth: 1.5
    property real fixedMaximum: -1
    property int windowMs: 120000
    readonly property bool mirrored: mirrorPoints !== null && mirrorPoints !== undefined

    antialiasing: true
    onPointsChanged: requestPaint()
    onMirrorPointsChanged: requestPaint()
    onLineColorChanged: requestPaint()
    onMirrorLineColorChanged: requestPaint()
    onFillColorChanged: requestPaint()
    onMirrorFillColorChanged: requestPaint()
    onGridColorChanged: requestPaint()
    onGridLevelsChanged: requestPaint()
    onDashedChanged: requestPaint()
    onLineWidthChanged: requestPaint()
    onFixedMaximumChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function newestTime(list) {
        return (list || []).reduce((newest, item) => {
            const time = Number(item.time);
            return isFinite(time) && time > newest ? time : newest;
        }, 0);
    }

    function peakValue(list) {
        return (list || []).reduce((peak, item) => {
            const value = Number(item.value);
            return isFinite(value) && value > peak ? value : peak;
        }, 0);
    }

    function drawGrid(ctx, axis, span) {
        ctx.strokeStyle = gridColor;
        ctx.lineWidth = 1;
        const levels = mirrored ? [0] : gridLevels;
        for (const raw of levels) {
            const level = mirrored ? 0 : Math.max(0, Math.min(1, Number(raw)));
            const y = Math.round(axis - level * span) + 0.5;
            ctx.beginPath();
            ctx.moveTo(0, y);
            ctx.lineTo(width, y);
            ctx.stroke();
        }
    }

    function drawSeries(ctx, list, oldest, maximum, axis, span, direction, stroke, fill, dash) {
        if (!list || list.length < 2)
            return;
        const pointX = point => Math.max(0, Math.min(width, (Number(point.time) - oldest) * width / windowMs));
        const pointY = point => {
            const value = Number(point.value);
            return axis + direction * Math.min(1, (isFinite(value) && value > 0 ? value : 0) / maximum) * span;
        };
        ctx.beginPath();
        ctx.moveTo(pointX(list[0]), axis);
        for (const point of list)
            ctx.lineTo(pointX(point), pointY(point));
        ctx.lineTo(pointX(list[list.length - 1]), axis);
        ctx.closePath();
        ctx.fillStyle = fill;
        ctx.fill();

        ctx.setLineDash(dash ? [3, 3] : []);
        ctx.beginPath();
        ctx.moveTo(pointX(list[0]), pointY(list[0]));
        for (let i = 1; i < list.length; i++)
            ctx.lineTo(pointX(list[i]), pointY(list[i]));
        ctx.strokeStyle = stroke;
        ctx.lineWidth = lineWidth;
        ctx.stroke();
        ctx.setLineDash([]);
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        ctx.clearRect(0, 0, width, height);
        if (width <= 0 || height <= 0)
            return;
        const newest = Math.max(newestTime(points), mirrored ? newestTime(mirrorPoints) : 0);
        if (newest <= 0)
            return;
        const oldest = newest - windowMs;
        let maximum = fixedMaximum;
        if (!(maximum > 0)) {
            maximum = Math.max(peakValue(points), mirrored ? peakValue(mirrorPoints) : 0) * 1.12;
            if (!(maximum > 0))
                maximum = 1;
        }
        const axis = mirrored ? height / 2 : height - 1;
        const span = mirrored ? height / 2 - 1 : height - 2;
        drawGrid(ctx, axis, span);
        if (mirrored)
            drawSeries(ctx, mirrorPoints, oldest, maximum, axis, span, 1, mirrorLineColor, mirrorFillColor, false);
        drawSeries(ctx, points, oldest, maximum, axis, span, -1, lineColor, fillColor, dashed);
    }
}
