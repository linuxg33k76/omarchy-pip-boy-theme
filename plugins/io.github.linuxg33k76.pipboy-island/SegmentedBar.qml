import QtQuick
import qs.Commons
import qs.Commons as Commons

Item {
  id: root

  property real value: 0 // 0..100
  property int segments: 12
  property color fillColor: Commons.Color.accent
  property color emptyColor: Util.alpha(Commons.Color.foreground, 0.14)
  property real gap: Style.space(2)

  implicitWidth: Style.space(120)
  implicitHeight: Style.space(8)

  Row {
    anchors.fill: parent
    spacing: root.gap

    Repeater {
      model: Math.max(1, root.segments)

      delegate: Rectangle {
        id: seg
        required property int index
        readonly property real threshold: ((index + 0.5) / Math.max(1, root.segments)) * 100
        readonly property bool lit: root.value >= threshold || (root.value > 0 && index === 0)

        width: Math.max(1, (root.width - root.gap * (Math.max(1, root.segments) - 1)) / Math.max(1, root.segments))
        height: root.height
        radius: Math.min(height / 2, Style.space(3))
        color: lit ? root.fillColor : root.emptyColor

        Behavior on color {
          ColorAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic }
        }
      }
    }
  }
}
