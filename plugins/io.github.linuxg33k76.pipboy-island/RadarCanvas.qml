import QtQuick
import qs.Commons
import qs.Commons as Commons

Rectangle {
  id: root

  property real windDeg: 0
  property bool hasData: false
  property color accentColor: Commons.Color.accent

  implicitWidth: Style.space(132)
  implicitHeight: Style.space(132)

  radius: Style.space(12)
  color: Util.mix(Commons.Color.background, accentColor, 0.06)
  border.width: 1
  border.color: Util.alpha(accentColor, 0.35)
  clip: true

  onWindDegChanged: radarCanvas.requestPaint()
  onHasDataChanged: radarCanvas.requestPaint()
  onAccentColorChanged: radarCanvas.requestPaint()
  onWidthChanged: radarCanvas.requestPaint()
  onHeightChanged: radarCanvas.requestPaint()

  Canvas {
    id: radarCanvas
    anchors.fill: parent
    anchors.margins: 1

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var w = width
      var h = height
      if (w <= 0 || h <= 0) return

      var cx = w / 2
      var cy = h / 2
      var maxR = Math.min(w, h) * 0.42
      var acc = root.accentColor

      // 14px coordinate grid mesh
      ctx.save()
      ctx.strokeStyle = String(Util.alpha(acc, 0.1))
      ctx.lineWidth = 1
      var step = Math.max(10, Style.space(14))
      for (var gx = cx % step; gx < w; gx += step) {
        ctx.beginPath()
        ctx.moveTo(gx, 0)
        ctx.lineTo(gx, h)
        ctx.stroke()
      }
      for (var gy = cy % step; gy < h; gy += step) {
        ctx.beginPath()
        ctx.moveTo(0, gy)
        ctx.lineTo(w, gy)
        ctx.stroke()
      }
      ctx.restore()

      // Concentric range rings
      ctx.save()
      ctx.strokeStyle = String(Util.alpha(acc, 0.28))
      ctx.lineWidth = 1
      for (var i = 1; i <= 3; i++) {
        ctx.beginPath()
        ctx.arc(cx, cy, (maxR / 3) * i, 0, Math.PI * 2)
        ctx.stroke()
      }

      // Crosshairs
      ctx.strokeStyle = String(Util.alpha(acc, 0.2))
      ctx.beginPath()
      ctx.moveTo(cx - maxR - 4, cy)
      ctx.lineTo(cx + maxR + 4, cy)
      ctx.moveTo(cx, cy - maxR - 4)
      ctx.lineTo(cx, cy + maxR + 4)
      ctx.stroke()
      ctx.restore()

      // Wind-bearing sweep wedge
      if (root.hasData) {
        var rad = ((root.windDeg - 90) * Math.PI) / 180
        var spread = 0.42
        ctx.save()
        var grad = ctx.createRadialGradient(cx, cy, 0, cx, cy, maxR)
        grad.addColorStop(0, String(Util.alpha(acc, 0.08)))
        grad.addColorStop(1, String(Util.alpha(acc, 0.34)))
        ctx.fillStyle = grad
        ctx.beginPath()
        ctx.moveTo(cx, cy)
        ctx.arc(cx, cy, maxR, rad - spread, rad + spread)
        ctx.closePath()
        ctx.fill()

        ctx.strokeStyle = String(acc)
        ctx.lineWidth = 1.5
        ctx.beginPath()
        ctx.moveTo(cx, cy)
        ctx.lineTo(cx + Math.cos(rad) * maxR, cy + Math.sin(rad) * maxR)
        ctx.stroke()

        // Waypoint blip diamond
        var bx = cx + Math.cos(rad) * (maxR * 0.62)
        var by = cy + Math.sin(rad) * (maxR * 0.62)
        var br = Style.space(4)
        ctx.fillStyle = String(acc)
        ctx.beginPath()
        ctx.moveTo(bx, by - br)
        ctx.lineTo(bx + br, by)
        ctx.lineTo(bx, by + br)
        ctx.lineTo(bx - br, by)
        ctx.closePath()
        ctx.fill()
        ctx.restore()
      }

      // Center player pip
      ctx.save()
      ctx.fillStyle = String(acc)
      ctx.beginPath()
      ctx.arc(cx, cy, Style.space(3), 0, Math.PI * 2)
      ctx.fill()
      ctx.restore()
    }
  }

  // Cardinal labels
  PlainText {
    text: "N"
    color: Util.alpha(root.accentColor, 0.72)
    font.pixelSize: Style.font.caption - 1
    font.bold: true
    anchors.top: parent.top
    anchors.topMargin: Style.space(3)
    anchors.horizontalCenter: parent.horizontalCenter
  }
  PlainText {
    text: "S"
    color: Util.alpha(root.accentColor, 0.72)
    font.pixelSize: Style.font.caption - 1
    font.bold: true
    anchors.bottom: parent.bottom
    anchors.bottomMargin: Style.space(3)
    anchors.horizontalCenter: parent.horizontalCenter
  }
  PlainText {
    text: "W"
    color: Util.alpha(root.accentColor, 0.72)
    font.pixelSize: Style.font.caption - 1
    font.bold: true
    anchors.left: parent.left
    anchors.leftMargin: Style.space(5)
    anchors.verticalCenter: parent.verticalCenter
  }
  PlainText {
    text: "E"
    color: Util.alpha(root.accentColor, 0.72)
    font.pixelSize: Style.font.caption - 1
    font.bold: true
    anchors.right: parent.right
    anchors.rightMargin: Style.space(5)
    anchors.verticalCenter: parent.verticalCenter
  }
}
