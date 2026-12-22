import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

BarWidget {
  id: root
  moduleName: "io.github.linuxg33k76.pipboy-island"

  // Preview overrides used by `omarchy agent look plugin --set ...`
  property string previewTab: ""
  property string previewMetric: ""
  property int previewHealth: -1

  readonly property var panelItem: panelLoader.item
  readonly property bool opened: panelItem ? panelItem.opened === true : false

  readonly property string activeTab: previewTab !== ""
    ? Model.normalizeTab(previewTab)
    : (panelItem ? panelItem.activeTab : "stat")

  readonly property int activeHealth: previewHealth >= 0
    ? previewHealth
    : (panelItem ? panelItem.healthScore : 100)

  readonly property string activeTier: Model.healthTierFor(activeHealth)

  readonly property string activeMetric: previewMetric !== ""
    ? previewMetric
    : (panelItem ? panelItem.pillMetric : "100%")

  readonly property color pillAccent: {
    if (activeTab === "stat") {
      if (activeTier === "critical") return Commons.Color.urgent
      if (activeTier === "elevated") return Commons.Color.warning
    }
    return Commons.Color.accent
  }

  readonly property int activeTabIndex: Math.max(0, Model.TABS.indexOf(activeTab))

  readonly property string activeTabLabel: {
    if (activeTab === "data") return i18n.t("tab.data")
    if (activeTab === "inv") return i18n.t("tab.inv")
    if (activeTab === "map") return i18n.t("tab.map")
    if (activeTab === "radio") return i18n.t("tab.radio")
    return i18n.t("tab.stat")
  }

  implicitWidth: capsule.implicitWidth + Style.space(4)
  implicitHeight: capsule.height + Style.space(2)

  function open() { if (panelItem) panelItem.open() }
  function close() { if (panelItem) panelItem.close() }
  function toggle() { if (panelItem) panelItem.toggle() }
  function closeForPopoutSwitch() { if (panelItem) panelItem.closeForPopoutSwitch() }
  function popoutSwitchClosing() { return panelItem ? panelItem.popoutSwitchClosing === true : false }

  Commons.Translations {
    id: i18n
    directory: Qt.resolvedUrl("i18n")
  }

  Loader {
    id: panelLoader
    active: root.bar !== null
    source: Qt.resolvedUrl("Panel.qml")
    onLoaded: {
      item.bar = Qt.binding(function() { return root.bar })
      item.settings = Qt.binding(function() { return root.settings })
      item.anchorItem = root
      item.hostWidget = root
    }
  }

  Rectangle {
    id: capsule
    anchors.centerIn: parent
    implicitWidth: pillRow.implicitWidth + Style.space(18)
    width: implicitWidth
    height: {
      var barH = (root.bar && root.bar.height > 0) ? root.bar.height : Style.space(26)
      return Math.max(Style.space(18), Math.min(barH - Style.space(4), Style.space(22)))
    }
    radius: height / 2
    color: root.opened
      ? Util.alpha(root.pillAccent, 0.22)
      : (pillMouse.containsMouse ? Util.alpha(root.pillAccent, 0.16) : Util.mix(Commons.Color.background, root.pillAccent, 0.08))
    border.width: 1
    border.color: root.opened || pillMouse.containsMouse
      ? root.pillAccent
      : Util.alpha(root.pillAccent, 0.55)

    Behavior on implicitWidth {
      NumberAnimation { duration: Style.duration(160); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    }
    Behavior on color {
      ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
    }
    Behavior on border.color {
      ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
    }

    Row {
      id: pillRow
      anchors.centerIn: parent
      spacing: Style.space(6)

      PlainText {
        text: "\u{F043C}"
        color: root.pillAccent
        font.pixelSize: Style.font.bodySmall
        anchors.verticalCenter: parent.verticalCenter
      }

      PlainText {
        text: root.activeTabLabel
        color: Commons.Color.foreground
        font.pixelSize: Style.font.caption
        font.bold: true
        font.letterSpacing: 0.6
        anchors.verticalCenter: parent.verticalCenter
      }

      PlainText {
        text: Model.cleanPlainText(root.activeMetric, 16)
        color: root.pillAccent
        font.pixelSize: Style.font.caption
        font.bold: true
        anchors.verticalCenter: parent.verticalCenter
      }

      // 5 animated mode indicator pips
      Row {
        spacing: Style.space(2)
        anchors.verticalCenter: parent.verticalCenter

        Repeater {
          model: 5
          delegate: Rectangle {
            required property int index
            readonly property bool isActive: index === root.activeTabIndex
            width: isActive ? Style.space(8) : Style.space(3)
            height: Style.space(3)
            radius: height / 2
            color: isActive ? root.pillAccent : Util.alpha(root.pillAccent, 0.3)

            Behavior on width {
              NumberAnimation { duration: Style.duration(150); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
            }
            Behavior on color {
              ColorAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
            }
          }
        }
      }
    }

    MouseArea {
      id: pillMouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
      cursorShape: Qt.PointingHandCursor
      onEntered: {
        if (root.bar) {
          var safeTip = Model.sanitizeText(
            i18n.t("tooltip").arg(root.activeTabLabel).arg(root.activeMetric),
            120
          )
          root.bar.showTooltip(root, safeTip)
        }
      }
      onExited: {
        if (root.bar) root.bar.hideTooltip(root)
      }
      onClicked: function(mouse) {
        if (root.bar) root.bar.hideTooltip(root)
        if (mouse.button === Qt.RightButton) {
          if (root.panelItem) root.panelItem.cycleTab(1)
        } else if (mouse.button === Qt.MiddleButton) {
          if (root.panelItem) root.panelItem.refreshActiveTab()
        } else {
          root.toggle()
        }
      }
      onWheel: function(wheel) {
        if (!root.panelItem) return
        if (wheel.angleDelta.y > 0) root.panelItem.cycleTab(-1)
        else if (wheel.angleDelta.y < 0) root.panelItem.cycleTab(1)
      }
    }
  }
}
