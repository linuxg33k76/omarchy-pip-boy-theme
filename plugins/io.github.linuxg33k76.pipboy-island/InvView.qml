import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model

Item {
  id: root

  required property var strings
  property var items: []
  property int selectedIndex: 0

  readonly property real totalBytes: Model.totalSizeBytes(items)

  signal openPath(string targetPath)

  function moveSelection(delta) {
    if (!items || items.length === 0) return
    var next = selectedIndex + delta
    if (next < 0) next = 0
    if (next >= items.length) next = items.length - 1
    selectedIndex = next
    ensureVisible()
  }

  function activateSelected() {
    if (!items || items.length === 0) return
    var idx = Math.max(0, Math.min(items.length - 1, selectedIndex))
    var entry = items[idx]
    if (entry && Model.isSafeAbsolutePath(entry.path)) {
      openPath(entry.path)
    }
  }

  function ensureVisible() {
    var rowH = Style.space(42)
    var y = selectedIndex * rowH
    if (y < flick.contentY) {
      flick.contentY = y
    } else if (y + rowH > flick.contentY + flick.height) {
      flick.contentY = Math.max(0, y + rowH - flick.height)
    }
  }

  implicitHeight: contentCol.implicitHeight

  Column {
    id: contentCol
    width: parent.width
    spacing: Style.space(6)

    // Inventory header strip
    Row {
      id: invHeader
      width: parent.width
      height: Style.space(22)
      spacing: Style.space(8)

      PlainText {
        id: countLabel
        text: root.strings.tn("inv.count", root.items.length).arg(Commons.I18n.formatNumber(root.items.length))
        color: Commons.Color.accent
        font.pixelSize: Style.font.caption
        font.bold: true
        anchors.verticalCenter: parent.verticalCenter
      }

      PlainText {
        text: root.strings.t("inv.weight").arg(Model.formatBytes(root.totalBytes, Commons.I18n.formatNumber))
          + "  ·  " + root.strings.t("inv.hint")
        color: Util.alpha(Commons.Color.foreground, 0.65)
        font.pixelSize: Style.font.caption
        horizontalAlignment: Text.AlignRight
        width: Math.max(40, invHeader.width - countLabel.implicitWidth - homeBtn.width - invHeader.spacing * 2)
        elide: Text.ElideRight
        anchors.verticalCenter: parent.verticalCenter
      }

      Rectangle {
        id: homeBtn
        width: homeRow.implicitWidth + Style.space(14)
        height: Style.space(20)
        radius: height / 2
        color: homeMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.24) : Util.alpha(Commons.Color.accent, 0.1)
        border.width: 1
        border.color: Util.alpha(Commons.Color.accent, 0.45)
        anchors.verticalCenter: parent.verticalCenter

        Row {
          id: homeRow
          anchors.centerIn: parent
          spacing: Style.space(4)

          PlainText {
            text: "\u{F0770}"
            color: Commons.Color.accent
            font.pixelSize: Style.font.caption - 1
          }
          PlainText {
            text: root.strings.t("inv.openHome")
            color: Commons.Color.accent
            font.pixelSize: Style.font.caption - 1
            font.bold: true
          }
        }

        MouseArea {
          id: homeMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            var homePath = Quickshell.env("HOME")
            if (Model.isSafeAbsolutePath(homePath)) {
              root.openPath(homePath)
            }
          }
        }
      }
    }

    // Scrollable list container sized for 6 whole rows
    Rectangle {
      width: parent.width
      height: root.items.length > 0 ? Math.min(Style.space(253), listCol.implicitHeight + Style.space(6)) : Style.space(120)
      radius: Style.space(12)
      color: Util.mix(Commons.Color.background, Commons.Color.accent, 0.03)
      border.width: 1
      border.color: Util.alpha(Commons.Color.accent, 0.25)
      clip: true

      PlainText {
        visible: root.items.length === 0
        anchors.centerIn: parent
        text: root.strings.t("inv.empty")
        color: Util.alpha(Commons.Color.foreground, 0.55)
        font.pixelSize: Style.font.bodySmall
      }

      Flickable {
        id: flick
        visible: root.items.length > 0
        anchors.fill: parent
        anchors.margins: Style.space(3)
        contentWidth: width
        contentHeight: listCol.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
          id: listCol
          width: flick.width
          spacing: Style.space(2)

          Repeater {
            model: root.items

            delegate: Rectangle {
              id: rowCard
              required property int index
              required property var modelData
              readonly property bool isSel: index === root.selectedIndex
              readonly property bool isHovered: rowMouse.containsMouse

              width: listCol.width
              height: Style.space(39)
              radius: Style.space(7)
              color: isSel
                ? Commons.Color.accent
                : (isHovered ? Util.alpha(Commons.Color.accent, 0.14) : "transparent")

              Behavior on color {
                ColorAnimation { duration: Style.duration(100); easing.type: Easing.OutCubic }
              }

              Row {
                anchors.fill: parent
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(6)
                spacing: Style.space(8)

                PlainText {
                  width: Style.space(12)
                  text: rowCard.isSel ? "▶" : " "
                  color: Commons.Color.background
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  anchors.verticalCenter: parent.verticalCenter
                }

                PlainText {
                  width: Style.space(16)
                  text: rowCard.modelData.icon
                  color: rowCard.isSel ? Commons.Color.background : Commons.Color.accent
                  font.pixelSize: Style.font.body
                  anchors.verticalCenter: parent.verticalCenter
                }

                Column {
                  width: parent.width - Style.space(126)
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: 0

                  PlainText {
                    text: rowCard.modelData.name
                    color: rowCard.isSel ? Commons.Color.background : Commons.Color.foreground
                    font.pixelSize: Style.font.bodySmall
                    font.bold: rowCard.isSel
                    elide: Text.ElideRight
                    width: parent.width
                  }

                  PlainText {
                    text: rowCard.modelData.dir
                    color: rowCard.isSel ? Util.alpha(Commons.Color.background, 0.78) : Util.alpha(Commons.Color.foreground, 0.52)
                    font.pixelSize: Style.font.caption - 1
                    elide: Text.ElideMiddle
                    width: parent.width
                  }
                }

                PlainText {
                  width: Style.space(52)
                  horizontalAlignment: Text.AlignRight
                  text: Model.formatBytes(rowCard.modelData.sizeBytes, Commons.I18n.formatNumber)
                  color: rowCard.isSel ? Commons.Color.background : Util.alpha(Commons.Color.foreground, 0.72)
                  font.pixelSize: Style.font.caption - 1
                  anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                  width: Style.space(26)
                  height: Style.space(26)
                  radius: height / 2
                  anchors.verticalCenter: parent.verticalCenter
                  color: dirMouse.containsMouse
                    ? (rowCard.isSel ? Util.alpha(Commons.Color.background, 0.22) : Util.alpha(Commons.Color.accent, 0.2))
                    : "transparent"

                  PlainText {
                    anchors.centerIn: parent
                    text: "\u{F0770}"
                    color: rowCard.isSel ? Commons.Color.background : Commons.Color.accent
                    font.pixelSize: Style.font.bodySmall
                  }

                  MouseArea {
                    id: dirMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: function(mouse) {
                      mouse.accepted = true
                      root.selectedIndex = rowCard.index
                      if (Model.isSafeAbsolutePath(rowCard.modelData.dir)) {
                        root.openPath(rowCard.modelData.dir)
                      }
                    }
                  }
                }
              }

              MouseArea {
                id: rowMouse
                anchors.fill: parent
                anchors.rightMargin: Style.space(34)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.selectedIndex = rowCard.index
                onClicked: {
                  root.selectedIndex = rowCard.index
                  root.openPath(rowCard.modelData.path)
                }
              }
            }
          }
        }
      }
    }
  }
}
