import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Rounded double-bezel CRT Overlay window for the Pip-Boy Dynamic Island.
// Coordinates popouts with the bar, primes Wayland keyboard focus, forwards
// clicks in the bar strip, and clips CRT bloom/sheen/scanlines cleanly.
PanelWindow {
  id: root

  required property bool open
  property bool editingInput: false
  property QtObject bar: null
  property Item anchorItem: null
  property var owner: null
  property real desiredWidth: Style.space(580)
  property real desiredHeight: Style.space(390)
  property real drawnHeight: desiredHeight
  property color accentColor: Commons.Color.accent

  signal closeRequested()

  default property alias contentData: innerContent.data

  readonly property var coordinatorKey: owner || root
  readonly property real topGap: {
    var b = bar
    var barH = b && b.height ? b.height : Style.space(32)
    return barH + Style.space(8)
  }
  readonly property real casingRadius: Style.space(22)
  readonly property real screenRadius: Style.space(16)
  readonly property real bezelPad: Style.space(8)

  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.namespace: "pipboy-island"
  WlrLayershell.keyboardFocus: open
    ? ((editingInput || !focusPrimed) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
    : WlrKeyboardFocus.None

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  property bool focusPrimed: false
  property bool closingAnim: false
  readonly property bool shown: open || closingAnim

  visible: shown

  Behavior on drawnHeight {
    NumberAnimation { duration: Style.duration(190); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
  }

  onOpenChanged: {
    if (open) {
      closingAnim = false
      focusPrimed = false
      if (bar && typeof bar.requestPopout === "function") bar.requestPopout(coordinatorKey)
      focusPrimeTimer.restart()
      crtOverlay.requestPaint()
    } else {
      closingAnim = true
      closeTimer.restart()
      if (bar && bar.activePopout === coordinatorKey && typeof bar.releasePopout === "function") {
        bar.releasePopout(coordinatorKey)
      }
    }
  }

  onAccentColorChanged: crtOverlay.requestPaint()
  onDrawnHeightChanged: crtOverlay.requestPaint()

  Timer {
    id: focusPrimeTimer
    interval: 80
    repeat: false
    onTriggered: root.focusPrimed = true
  }

  Timer {
    id: closeTimer
    interval: Math.max(0, Style.duration(130))
    repeat: false
    onTriggered: {
      if (!root.open) root.closingAnim = false
    }
  }

  function tryForwardBarClick(mouseX, mouseY) {
    if (!root.bar || !root.bar.clickTargets) return false
    var targets = root.bar.clickTargets
    for (var i = 0; i < targets.length; i++) {
      var target = targets[i]
      if (!target || !target.visible) continue
      try {
        var pos = root.contentItem.mapToItem(target, mouseX, mouseY)
        if (pos.x >= 0 && pos.x <= target.width && pos.y >= 0 && pos.y <= target.height) {
          return false
        }
      } catch (e) {}
    }
    return false
  }

  // Full-screen outside-click dismissal layer
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: function(mouse) {
      if (root.open) {
        root.tryForwardBarClick(mouse.x, mouse.y)
        root.closeRequested()
      }
    }
  }

  // Centered double-bezel CRT housing
  Rectangle {
    id: casing
    width: Math.min(root.width - Style.space(24), root.desiredWidth)
    height: Math.min(root.height - root.topGap - Style.space(16), root.drawnHeight)
    anchors.horizontalCenter: parent.horizontalCenter
    y: root.topGap
    radius: root.casingRadius
    color: Util.mix(Commons.Color.background, root.accentColor, 0.08)
    border.width: 2
    border.color: Util.alpha(root.accentColor, 0.58)

    opacity: root.open ? 1 : 0
    scale: root.open ? 1 : 0.96
    transformOrigin: Item.Top

    Behavior on opacity {
      NumberAnimation {
        duration: root.open ? Style.duration(180) : Style.duration(120)
        easing.type: Easing.OutCubic
      }
    }
    Behavior on scale {
      NumberAnimation {
        duration: root.open ? Style.duration(180) : Style.duration(120)
        easing.type: Easing.Bezier
        easing.bezierCurve: Style.easeOut
      }
    }

    // Absorb clicks inside the housing so they don't dismiss
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.AllButtons
      onPressed: function(mouse) { mouse.accepted = true }
    }

    // Four subtle corner rivets
    Repeater {
      model: [
        { ax: 0, ay: 0 },
        { ax: 1, ay: 0 },
        { ax: 0, ay: 1 },
        { ax: 1, ay: 1 }
      ]
      delegate: Rectangle {
        required property var modelData
        width: Style.space(4)
        height: Style.space(4)
        radius: width / 2
        color: Util.alpha(root.accentColor, 0.42)
        x: modelData.ax === 0 ? Style.space(7) : casing.width - Style.space(11)
        y: modelData.ay === 0 ? Style.space(7) : casing.height - Style.space(11)
      }
    }

    // Recessed rounded CRT screen
    Rectangle {
      id: crtScreen
      anchors.fill: parent
      anchors.margins: root.bezelPad
      radius: root.screenRadius
      color: Commons.Color.background
      border.width: 1
      border.color: Util.alpha(root.accentColor, 0.28)
      clip: true

      Item {
        id: innerContent
        anchors.fill: parent
        anchors.margins: Style.space(12)
      }

      // CRT phosphor bloom, top glass sheen, and 3px scanlines clipped to rounded inner rect
      Canvas {
        id: crtOverlay
        anchors.fill: parent

        onPaint: {
          var ctx = getContext("2d")
          ctx.reset()
          var w = width
          var h = height
          if (w <= 0 || h <= 0) return
          var r = root.screenRadius

          ctx.save()
          ctx.beginPath()
          ctx.roundedRect(0, 0, w, h, r, r)
          ctx.clip()

          // Subtle center phosphor bloom
          var bloom = ctx.createRadialGradient(w * 0.5, h * 0.42, w * 0.08, w * 0.5, h * 0.5, Math.max(w, h) * 0.65)
          bloom.addColorStop(0, String(Util.alpha(root.accentColor, 0.06)))
          bloom.addColorStop(1, "rgba(0,0,0,0)")
          ctx.fillStyle = bloom
          ctx.fillRect(0, 0, w, h)

          // Top glass sheen
          var sheen = ctx.createLinearGradient(0, 0, 0, h * 0.24)
          sheen.addColorStop(0, String(Util.alpha("#ffffff", 0.045)))
          sheen.addColorStop(1, "rgba(255,255,255,0)")
          ctx.fillStyle = sheen
          ctx.fillRect(0, 0, w, h * 0.24)

          // Crisp 3px horizontal CRT scanlines
          ctx.fillStyle = "rgba(0,0,0,0.14)"
          for (var y = 0; y < h; y += 3) {
            ctx.fillRect(0, y, w, 1)
          }

          ctx.restore()
        }
      }
    }
  }
}
