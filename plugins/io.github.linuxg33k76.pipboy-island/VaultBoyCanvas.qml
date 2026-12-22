import QtQuick
import qs.Commons
import qs.Commons as Commons

Item {
  id: root

  property color statusColor: Commons.Color.accent
  property real cpuCondition: 100   // 0..100 (100 - cpuPct)
  property real memCondition: 100
  property real diskCondition: 100
  property real pwrCondition: 100

  readonly property string spriteUrl: Qt.resolvedUrl("assets/vaultboy.png")

  implicitWidth: Style.space(138)
  implicitHeight: Style.space(200)

  onStatusColorChanged: {
    spriteCanvas.requestPaint()
    overlayCanvas.requestPaint()
  }
  onCpuConditionChanged: overlayCanvas.requestPaint()
  onMemConditionChanged: overlayCanvas.requestPaint()
  onDiskConditionChanged: overlayCanvas.requestPaint()
  onPwrConditionChanged: overlayCanvas.requestPaint()
  onWidthChanged: {
    spriteCanvas.requestPaint()
    overlayCanvas.requestPaint()
  }
  onHeightChanged: {
    spriteCanvas.requestPaint()
    overlayCanvas.requestPaint()
  }

  function colorForCond(cond) {
    if (cond <= 20) return Commons.Color.urgent
    if (cond <= 45) return Commons.Color.warning
    return root.statusColor
  }

  Image {
    id: spriteMeta
    source: root.spriteUrl
    visible: false
    cache: true
    onStatusChanged: {
      if (status === Image.Ready) spriteCanvas.requestPaint()
    }
  }

  Canvas {
    id: spriteCanvas
    anchors.fill: parent

    Component.onCompleted: loadImage(root.spriteUrl)
    onImageLoaded: requestPaint()

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      if (!isImageLoaded(root.spriteUrl)) return
      var w = width
      var h = height
      if (w <= 0 || h <= 0) return

      var padX = Style.space(14)
      var padTop = Style.space(22)
      var padBot = Style.space(28)
      var boxW = Math.max(10, w - padX * 2)
      var boxH = Math.max(10, h - padTop - padBot)

      var iw = spriteMeta.implicitWidth > 0 ? spriteMeta.implicitWidth : 224
      var ih = spriteMeta.implicitHeight > 0 ? spriteMeta.implicitHeight : 336
      var scale = Math.min(boxW / iw, boxH / ih)
      var dw = iw * scale
      var dh = ih * scale
      var dx = (w - dw) / 2
      var dy = padTop + (boxH - dh) / 2

      ctx.save()
      ctx.drawImage(root.spriteUrl, dx, dy, dw, dh)
      ctx.globalCompositeOperation = "source-in"
      ctx.fillStyle = String(root.statusColor)
      ctx.fillRect(0, 0, w, h)
      ctx.restore()
    }
  }

  Canvas {
    id: overlayCanvas
    anchors.fill: parent

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var w = width
      var h = height
      if (w <= 0 || h <= 0) return

      // Ground diagnostic ellipse under boots
      ctx.save()
      ctx.strokeStyle = String(Util.alpha(root.statusColor, 0.35))
      ctx.fillStyle = String(Util.alpha(root.statusColor, 0.08))
      ctx.lineWidth = 1.5
      ctx.beginPath()
      ctx.ellipse(w * 0.2, h - Style.space(32), w * 0.6, Style.space(10))
      ctx.fill()
      ctx.stroke()
      ctx.restore()

      // Four non-overlapping Fallout limb-condition bars:
      // top-center (CPU), lower-left (DISK), upper-right (PWR), bottom-center (MEM)
      var barW = Style.space(28)
      var barH = Style.space(5)
      drawCondBar(ctx, (w - barW) / 2, Style.space(8), barW, barH, root.cpuCondition)
      drawCondBar(ctx, Style.space(6), h * 0.56, barW * 0.88, barH, root.diskCondition)
      drawCondBar(ctx, w - barW * 0.88 - Style.space(6), h * 0.28, barW * 0.88, barH, root.pwrCondition)
      drawCondBar(ctx, (w - barW) / 2, h - Style.space(12), barW, barH, root.memCondition)
    }

    function drawCondBar(ctx, x, y, w, h, cond) {
      var pct = Math.max(0, Math.min(100, Number(cond) || 0)) / 100
      var col = root.colorForCond(cond)
      var r = h / 2

      // Track
      ctx.save()
      ctx.fillStyle = String(Util.alpha(Commons.Color.foreground, 0.16))
      ctx.beginPath()
      ctx.roundedRect(x, y, w, h, r, r)
      ctx.fill()

      // Fill
      var fw = Math.max(h, w * pct)
      if (pct > 0) {
        ctx.fillStyle = String(col)
        ctx.beginPath()
        ctx.roundedRect(x, y, fw, h, r, r)
        ctx.fill()
      }
      ctx.restore()
    }
  }
}
