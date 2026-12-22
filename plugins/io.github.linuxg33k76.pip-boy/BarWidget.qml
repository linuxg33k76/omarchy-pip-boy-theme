import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.linuxg33k76.pip-boy"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property string colorMode: "green"
  property string currentThemeSlug: ""
  property bool popupOpen: false

  readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/omarchy"
  readonly property bool isPipBoyActive: currentThemeSlug === "pip-boy"

  readonly property var modes: [
    { id: "green", labelKey: "mode.green", descKey: "mode.green.desc", swatch: "#2eff66" },
    { id: "amber", labelKey: "mode.amber", descKey: "mode.amber.desc", swatch: "#ffa324" },
    { id: "blue", labelKey: "mode.blue", descKey: "mode.blue.desc", swatch: "#2ec4ff" }
  ]

  function normalizeColor(raw) {
    var val = String(raw || "").trim().toLowerCase()
    if (val === "green" || val === "amber" || val === "blue") return val
    return "green"
  }

  function modeLabel(modeId) {
    if (modeId === "amber") return strings.t("mode.amber")
    if (modeId === "blue") return strings.t("mode.blue")
    return strings.t("mode.green")
  }

  function applyColor(modeId) {
    var safe = normalizeColor(modeId)
    root.colorMode = safe
    root.popupOpen = false
    if (root.bar) root.bar.run("pip-boy-color set " + safe)
  }

  function cycleColor() {
    var next = "green"
    if (root.colorMode === "green") next = "amber"
    else if (root.colorMode === "amber") next = "blue"
    applyColor(next)
  }

  function close() {
    popupOpen = false
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  FileView {
    id: colorStateFile
    path: root.stateDir + "/pip-boy-color"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.colorMode = root.normalizeColor(text())
    onLoadFailed: root.colorMode = "green"
  }

  FileView {
    id: themeNameFile
    path: root.stateDir + "/current/theme.name"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.currentThemeSlug = String(text() || "").trim()
    onLoadFailed: root.currentThemeSlug = ""
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // Material Design radioactive trefoil (md-radioactive, U+F043C)
    text: "󰐼"
    active: false
    tooltipText: strings.t("tooltip").arg(root.modeLabel(root.colorMode))
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.cycleColor()
      } else {
        if (!root.popupOpen) {
          colorStateFile.reload()
          themeNameFile.reload()
        }
        root.popupOpen = !root.popupOpen
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(268))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(6)

      Row {
        width: parent.width
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          text: "󰐼"
          color: Commons.Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.heading
          anchors.verticalCenter: parent.verticalCenter
        }

        Column {
          width: parent.width - Style.space(28)
          spacing: Style.space(1)

          Text {
            textFormat: Text.PlainText
            text: strings.t("title")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
            elide: Text.ElideRight
            width: parent.width
          }

          Text {
            textFormat: Text.PlainText
            text: root.isPipBoyActive
              ? strings.t("subtitle.active").arg(root.modeLabel(root.colorMode))
              : strings.t("subtitle.inactive")
            color: Commons.Color.popups.text
            opacity: 0.72
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
            width: parent.width
          }
        }
      }

      Rectangle {
        width: parent.width
        height: 1
        color: Commons.Color.popups.text
        opacity: 0.22
      }

      Text {
        textFormat: Text.PlainText
        text: strings.t("section.display")
        color: Commons.Color.popups.text
        opacity: 0.72
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
      }

      Repeater {
        model: root.modes

        delegate: Rectangle {
          id: modeRow
          required property var modelData
          readonly property bool isCurrent: root.colorMode === modelData.id
          readonly property bool hovered: rowMouse.containsMouse

          width: column.width
          height: Style.space(42)
          radius: Style.spacing.sm
          color: isCurrent
            ? Style.selectedFillFor(Commons.Color.popups.text, Commons.Color.accent)
            : (hovered ? Style.hoverFillFor(Commons.Color.popups.text, Commons.Color.accent) : "transparent")
          border.width: isCurrent ? 1 : 0
          border.color: modelData.swatch

          Behavior on color {
            ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
          }

          Row {
            anchors.fill: parent
            anchors.leftMargin: Style.space(10)
            anchors.rightMargin: Style.space(10)
            spacing: Style.space(10)

            Rectangle {
              width: Style.space(12)
              height: Style.space(12)
              radius: width / 2
              color: modeRow.modelData.swatch
              anchors.verticalCenter: parent.verticalCenter
            }

            Column {
              width: parent.width - Style.space(46)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(1)

              Text {
                textFormat: Text.PlainText
                text: strings.t(modeRow.modelData.labelKey)
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.bold: modeRow.isCurrent
                elide: Text.ElideRight
                width: parent.width
              }

              Text {
                textFormat: Text.PlainText
                text: strings.t(modeRow.modelData.descKey)
                color: Commons.Color.popups.text
                opacity: 0.72
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                elide: Text.ElideRight
                width: parent.width
              }
            }

            Text {
              textFormat: Text.PlainText
              text: modeRow.isCurrent ? "󰄬" : ""
              color: modeRow.modelData.swatch
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              width: Style.space(16)
              horizontalAlignment: Text.AlignRight
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.applyColor(modeRow.modelData.id)
          }
        }
      }

      Rectangle {
        width: parent.width
        height: 1
        color: Commons.Color.popups.text
        opacity: 0.22
      }

      Rectangle {
        id: islandRow
        width: parent.width
        height: Style.space(30)
        radius: Style.spacing.sm
        color: islandMouse.containsMouse
          ? Style.hoverFillFor(Commons.Color.popups.text, Commons.Color.accent)
          : "transparent"

        Behavior on color {
          ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
        }

        Row {
          anchors.fill: parent
          anchors.leftMargin: Style.space(10)
          anchors.rightMargin: Style.space(10)
          spacing: Style.space(8)

          Text {
            textFormat: Text.PlainText
            text: "\u{F043C}"
            color: Commons.Color.accent
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            anchors.verticalCenter: parent.verticalCenter
          }

          Text {
            textFormat: Text.PlainText
            text: strings.t("action.island")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        MouseArea {
          id: islandMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            root.popupOpen = false
            if (root.bar) root.bar.run("omarchy-shell io.github.linuxg33k76.pipboy-island open")
          }
        }
      }

      Rectangle {
        id: wallpaperRow
        width: parent.width
        height: Style.space(30)
        radius: Style.spacing.sm
        color: wallpaperMouse.containsMouse
          ? Style.hoverFillFor(Commons.Color.popups.text, Commons.Color.accent)
          : "transparent"

        Behavior on color {
          ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
        }

        Row {
          anchors.fill: parent
          anchors.leftMargin: Style.space(10)
          anchors.rightMargin: Style.space(10)
          spacing: Style.space(8)

          Text {
            textFormat: Text.PlainText
            text: "󰋩"
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            anchors.verticalCenter: parent.verticalCenter
          }

          Text {
            textFormat: Text.PlainText
            text: strings.t("action.wallpaper")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        MouseArea {
          id: wallpaperMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            root.popupOpen = false
            if (root.bar) root.bar.run("omarchy theme bg next")
          }
        }
      }

      Rectangle {
        id: screensaverRow
        width: parent.width
        height: Style.space(30)
        radius: Style.spacing.sm
        color: screensaverMouse.containsMouse
          ? Style.hoverFillFor(Commons.Color.popups.text, Commons.Color.accent)
          : "transparent"

        Behavior on color {
          ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
        }

        Row {
          anchors.fill: parent
          anchors.leftMargin: Style.space(10)
          anchors.rightMargin: Style.space(10)
          spacing: Style.space(8)

          Text {
            textFormat: Text.PlainText
            text: "󱄄"
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            anchors.verticalCenter: parent.verticalCenter
          }

          Text {
            textFormat: Text.PlainText
            text: strings.t("action.screensaver")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        MouseArea {
          id: screensaverMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            root.popupOpen = false
            if (root.bar) root.bar.run("omarchy-launch-screensaver force")
          }
        }
      }
    }
  }
}
