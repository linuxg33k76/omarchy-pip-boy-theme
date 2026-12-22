import QtQuick
import qs.Commons
import qs.Commons as Commons

Item {
  id: root

  property var tabs: []
  property int currentIndex: 0
  property color lineColor: Commons.Color.accent
  property color mutedColor: Util.alpha(Commons.Color.foreground, 0.62)

  signal tabSelected(int index)

  implicitWidth: Style.space(520)
  implicitHeight: Style.space(34)

  onCurrentIndexChanged: railCanvas.requestPaint()
  onLineColorChanged: railCanvas.requestPaint()
  onWidthChanged: railCanvas.requestPaint()
  onHeightChanged: railCanvas.requestPaint()

  Canvas {
    id: railCanvas
    anchors.fill: parent

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var w = width
      var h = height
      if (w <= 0 || h <= 0) return

      var count = Math.max(1, root.tabs.length)
      var sidePad = Style.space(8)
      var usableW = w - sidePad * 2
      var slotW = usableW / count
      var activeIdx = Math.max(0, Math.min(count - 1, root.currentIndex))
      var tabL = sidePad + activeIdx * slotW + Style.space(6)
      var tabR = sidePad + (activeIdx + 1) * slotW - Style.space(6)
      var baseY = h - Style.space(6)
      var topY = Style.space(2)
      var r = Style.space(7)
      var dropY = h - Style.space(1)

      ctx.save()
      ctx.strokeStyle = String(root.lineColor)
      ctx.lineWidth = 2
      ctx.lineJoin = "round"
      ctx.lineCap = "round"

      // Soft phosphor glow pass
      ctx.save()
      ctx.strokeStyle = String(Util.alpha(root.lineColor, 0.25))
      ctx.lineWidth = 5
      drawRailPath(ctx, sidePad, w - sidePad, tabL, tabR, baseY, topY, r, dropY)
      ctx.stroke()
      ctx.restore()

      drawRailPath(ctx, sidePad, w - sidePad, tabL, tabR, baseY, topY, r, dropY)
      ctx.stroke()
      ctx.restore()
    }

    function drawRailPath(ctx, leftX, rightX, tabL, tabR, baseY, topY, r, dropY) {
      ctx.beginPath()
      ctx.moveTo(leftX, dropY)
      ctx.lineTo(leftX, baseY)
      ctx.lineTo(tabL - r, baseY)
      ctx.quadraticCurveTo(tabL, baseY, tabL, baseY - r)
      ctx.lineTo(tabL, topY + r)
      ctx.quadraticCurveTo(tabL, topY, tabL + r, topY)
      ctx.lineTo(tabR - r, topY)
      ctx.quadraticCurveTo(tabR, topY, tabR, topY + r)
      ctx.lineTo(tabR, baseY - r)
      ctx.quadraticCurveTo(tabR, baseY, tabR + r, baseY)
      ctx.lineTo(rightX, baseY)
      ctx.lineTo(rightX, dropY)
    }
  }

  Row {
    anchors.fill: parent
    anchors.leftMargin: Style.space(8)
    anchors.rightMargin: Style.space(8)

    Repeater {
      model: root.tabs

      delegate: Item {
        id: tabItem
        required property int index
        required property var modelData
        readonly property bool isActive: index === root.currentIndex
        readonly property bool isHovered: tabMouse.containsMouse

        width: parent.width / Math.max(1, root.tabs.length)
        height: parent.height - Style.space(4)

        PlainText {
          anchors.centerIn: parent
          anchors.verticalCenterOffset: tabItem.isActive ? -Style.space(1) : Style.space(1)
          text: String(tabItem.modelData.label || "")
          color: tabItem.isActive
            ? root.lineColor
            : (tabItem.isHovered ? Commons.Color.foreground : root.mutedColor)
          font.pixelSize: tabItem.isActive ? Style.font.body : Style.font.bodySmall
          font.bold: true
          font.letterSpacing: 1.2

          Behavior on color {
            ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
          }
        }

        MouseArea {
          id: tabMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: root.tabSelected(tabItem.index)
        }
      }
    }
  }
}
