import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model

Item {
  id: root

  required property var strings
  property var telemetry: null
  property int healthScore: 100
  property string healthTier: "optimal"
  property bool showBatteryEta: false

  readonly property bool canShowBatteryEta: root.telemetry !== null &&
    root.telemetry.hasBattery === true &&
    root.telemetry.batteryEtaSeconds !== null &&
    root.telemetry.batteryEtaSeconds > 0

  Timer {
    id: pwrCycleTimer
    interval: 3000
    repeat: true
    running: root.visible && root.canShowBatteryEta
    onTriggered: root.showBatteryEta = !root.showBatteryEta
  }

  onCanShowBatteryEtaChanged: {
    if (!canShowBatteryEta) showBatteryEta = false
  }

  function pwrDisplayText(m) {
    if (!m) return "--"
    if (root.showBatteryEta && root.canShowBatteryEta) {
      var eta = Model.formatBatteryEta(m.batteryEtaSeconds)
      var st = String(m.batteryStatus || "").toLowerCase()
      return st === "charging"
        ? root.strings.t("stat.bat.etaCharging").arg(eta)
        : root.strings.t("stat.bat.eta").arg(eta)
    }
    return root.pwrLabel(m) + " " + Commons.I18n.formatNumber(Math.round(m.batteryPercent)) + "%"
  }

  readonly property color statusColor: {
    if (healthTier === "critical") return Commons.Color.urgent
    if (healthTier === "elevated") return Commons.Color.warning
    return Commons.Color.accent
  }

  function colorForSeverity(pct) {
    var sev = Model.metricSeverity(pct)
    if (sev === "urgent") return Commons.Color.urgent
    if (sev === "warning") return Commons.Color.warning
    return Commons.Color.accent
  }

  function pwrLabel(m) {
    if (!m) return root.strings.t("stat.ac")
    if (!m.hasBattery) return root.strings.t("stat.ac")
    var st = String(m.batteryStatus || "").toLowerCase()
    if (st === "charging") return root.strings.t("stat.bat.charging")
    if (st === "discharging") return root.strings.t("stat.bat.discharging")
    if (st === "full") return root.strings.t("stat.bat.full")
    return root.strings.t("stat.bat.discharging")
  }

  implicitHeight: contentCol.implicitHeight

  Column {
    id: contentCol
    width: parent.width
    spacing: Style.space(8)

    Row {
      id: mainRow
      width: parent.width
      spacing: Style.space(10)

      // Left Vault Boy diagnostic chamber
      Rectangle {
        id: vaultChamber
        width: Style.space(146)
        height: Style.space(226)
        radius: Style.space(12)
        color: Util.mix(Commons.Color.background, root.statusColor, 0.05)
        border.width: 1
        border.color: Util.alpha(root.statusColor, 0.35)

        Rectangle {
          id: tierPill
          anchors.top: parent.top
          anchors.topMargin: Style.space(8)
          anchors.horizontalCenter: parent.horizontalCenter
          width: tierText.implicitWidth + Style.space(14)
          height: Style.space(20)
          radius: height / 2
          color: Util.alpha(root.statusColor, 0.16)
          border.width: 1
          border.color: Util.alpha(root.statusColor, 0.55)

          PlainText {
            id: tierText
            anchors.centerIn: parent
            text: root.strings.t("tier." + root.healthTier) + " " + Commons.I18n.formatNumber(root.healthScore) + "%"
            color: root.statusColor
            font.pixelSize: Style.font.caption
            font.bold: true
          }
        }

        VaultBoyCanvas {
          anchors.top: tierPill.bottom
          anchors.topMargin: Style.space(2)
          anchors.bottom: parent.bottom
          anchors.bottomMargin: Style.space(4)
          anchors.horizontalCenter: parent.horizontalCenter
          width: parent.width - Style.space(8)
          statusColor: root.statusColor
          cpuCondition: root.telemetry ? Model.limbConditionFor(root.telemetry.cpuPercent) : 100
          memCondition: root.telemetry ? Model.limbConditionFor(root.telemetry.memPercent) : 100
          diskCondition: root.telemetry ? Model.limbConditionFor(root.telemetry.diskPercent) : 100
          pwrCondition: root.telemetry ? (root.telemetry.hasBattery ? root.telemetry.batteryPercent : 100) : 100
        }
      }

      // Right column: CPU, MEM, DISK, PWR cards
      Column {
        id: cardsCol
        width: mainRow.width - vaultChamber.width - mainRow.spacing
        spacing: Style.space(6)

        // CPU
        Rectangle {
          width: cardsCol.width
          height: Style.space(52)
          radius: Style.space(10)
          color: Util.mix(Commons.Color.background, Commons.Color.accent, 0.04)
          border.width: 1
          border.color: Util.alpha(root.colorForSeverity(root.telemetry ? root.telemetry.cpuPercent : 0), 0.3)

          Column {
            anchors.fill: parent
            anchors.margins: Style.space(8)
            spacing: Style.space(6)

            Row {
              width: parent.width
              PlainText {
                text: "\u{F061A}  " + root.strings.t("stat.cpu")
                color: Commons.Color.foreground
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                width: parent.width * 0.45
              }
              PlainText {
                text: root.telemetry
                  ? (Commons.I18n.formatNumber(Math.round(root.telemetry.cpuPercent)) + "%"
                    + (root.telemetry.tempC !== null ? " · " + root.strings.t("stat.temp").arg(Commons.I18n.formatNumber(Math.round(root.telemetry.tempC))) : ""))
                  : "--"
                color: root.colorForSeverity(root.telemetry ? root.telemetry.cpuPercent : 0)
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                horizontalAlignment: Text.AlignRight
                width: parent.width * 0.55
              }
            }

            SegmentedBar {
              width: parent.width
              height: Style.space(8)
              segments: 16
              value: root.telemetry ? root.telemetry.cpuPercent : 0
              fillColor: root.colorForSeverity(root.telemetry ? root.telemetry.cpuPercent : 0)
            }
          }
        }

        // MEM
        Rectangle {
          width: cardsCol.width
          height: Style.space(52)
          radius: Style.space(10)
          color: Util.mix(Commons.Color.background, Commons.Color.accent, 0.04)
          border.width: 1
          border.color: Util.alpha(root.colorForSeverity(root.telemetry ? root.telemetry.memPercent : 0), 0.3)

          Column {
            anchors.fill: parent
            anchors.margins: Style.space(8)
            spacing: Style.space(6)

            Row {
              width: parent.width
              PlainText {
                text: "\u{F035B}  " + root.strings.t("stat.mem")
                color: Commons.Color.foreground
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                width: parent.width * 0.38
              }
              PlainText {
                text: root.telemetry
                  ? (Model.formatBytes(root.telemetry.memUsedBytes, Commons.I18n.formatNumber) + " / " + Model.formatBytes(root.telemetry.memTotalBytes, Commons.I18n.formatNumber))
                  : "--"
                color: root.colorForSeverity(root.telemetry ? root.telemetry.memPercent : 0)
                font.pixelSize: Style.font.caption
                font.bold: true
                horizontalAlignment: Text.AlignRight
                width: parent.width * 0.62
                elide: Text.ElideRight
              }
            }

            SegmentedBar {
              width: parent.width
              height: Style.space(8)
              segments: 16
              value: root.telemetry ? root.telemetry.memPercent : 0
              fillColor: root.colorForSeverity(root.telemetry ? root.telemetry.memPercent : 0)
            }
          }
        }

        // DISK
        Rectangle {
          width: cardsCol.width
          height: Style.space(52)
          radius: Style.space(10)
          color: Util.mix(Commons.Color.background, Commons.Color.accent, 0.04)
          border.width: 1
          border.color: Util.alpha(root.colorForSeverity(root.telemetry ? root.telemetry.diskPercent : 0), 0.3)

          Column {
            anchors.fill: parent
            anchors.margins: Style.space(8)
            spacing: Style.space(6)

            Row {
              width: parent.width
              PlainText {
                text: "\u{F02CA}  " + root.strings.t("stat.disk")
                color: Commons.Color.foreground
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                width: parent.width * 0.38
              }
              PlainText {
                text: root.telemetry
                  ? (Model.formatBytes(root.telemetry.diskUsedBytes, Commons.I18n.formatNumber) + " / " + Model.formatBytes(root.telemetry.diskTotalBytes, Commons.I18n.formatNumber))
                  : "--"
                color: root.colorForSeverity(root.telemetry ? root.telemetry.diskPercent : 0)
                font.pixelSize: Style.font.caption
                font.bold: true
                horizontalAlignment: Text.AlignRight
                width: parent.width * 0.62
                elide: Text.ElideRight
              }
            }

            SegmentedBar {
              width: parent.width
              height: Style.space(8)
              segments: 16
              value: root.telemetry ? root.telemetry.diskPercent : 0
              fillColor: root.colorForSeverity(root.telemetry ? root.telemetry.diskPercent : 0)
            }
          }
        }

        // PWR
        Rectangle {
          width: cardsCol.width
          height: Style.space(52)
          radius: Style.space(10)
          color: Util.mix(Commons.Color.background, Commons.Color.accent, 0.04)
          border.width: 1
          border.color: Util.alpha(Commons.Color.accent, 0.3)

          MouseArea {
            anchors.fill: parent
            enabled: root.canShowBatteryEta
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
              root.showBatteryEta = !root.showBatteryEta
              pwrCycleTimer.restart()
            }
          }

          Column {
            anchors.fill: parent
            anchors.margins: Style.space(8)
            spacing: Style.space(6)

            Row {
              width: parent.width
              PlainText {
                text: "\u{F0079}  " + root.strings.t("stat.pwr")
                color: Commons.Color.foreground
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                width: parent.width * 0.4
              }
              PlainText {
                text: root.pwrDisplayText(root.telemetry)
                color: (root.telemetry && root.telemetry.hasBattery && root.telemetry.batteryPercent < 20 && String(root.telemetry.batteryStatus).toLowerCase() === "discharging")
                  ? Commons.Color.urgent
                  : Commons.Color.accent
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                horizontalAlignment: Text.AlignRight
                width: parent.width * 0.6
                elide: Text.ElideRight
              }
            }

            SegmentedBar {
              width: parent.width
              height: Style.space(8)
              segments: 16
              value: root.telemetry ? root.telemetry.batteryPercent : 100
              fillColor: (root.telemetry && root.telemetry.hasBattery && root.telemetry.batteryPercent < 20 && String(root.telemetry.batteryStatus).toLowerCase() === "discharging")
                ? Commons.Color.urgent
                : Commons.Color.accent
            }
          }
        }
      }
    }

    // Bottom system telemetry strip
    Rectangle {
      width: parent.width
      height: Style.space(26)
      radius: Style.space(8)
      color: Util.mix(Commons.Color.background, Commons.Color.accent, 0.05)
      border.width: 1
      border.color: Util.alpha(Commons.Color.accent, 0.22)

      Row {
        anchors.fill: parent
        anchors.leftMargin: Style.space(10)
        anchors.rightMargin: Style.space(10)
        spacing: Style.space(10)

        PlainText {
          text: root.telemetry
            ? root.strings.t("stat.uptime").arg(Model.formatUptime(root.telemetry.uptimeSeconds))
            : root.strings.t("stat.waiting")
          color: Commons.Color.accent
          font.pixelSize: Style.font.caption
          font.bold: true
          anchors.verticalCenter: parent.verticalCenter
        }

        PlainText {
          text: root.telemetry
            ? root.strings.t("stat.load").arg(Commons.I18n.formatNumber(root.telemetry.load1, 2))
            : ""
          color: Util.alpha(Commons.Color.foreground, 0.78)
          font.pixelSize: Style.font.caption
          anchors.verticalCenter: parent.verticalCenter
        }

        PlainText {
          text: root.telemetry
            ? (root.telemetry.kernel + " · " + root.telemetry.arch)
            : ""
          color: Util.alpha(Commons.Color.foreground, 0.62)
          font.pixelSize: Style.font.caption
          elide: Text.ElideRight
          anchors.verticalCenter: parent.verticalCenter
          width: Math.max(40, parent.width - Style.space(190))
          horizontalAlignment: Text.AlignRight
        }
      }
    }
  }
}
