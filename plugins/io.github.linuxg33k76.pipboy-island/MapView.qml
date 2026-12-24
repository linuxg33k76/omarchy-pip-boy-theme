import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model

Item {
  id: root

  required property var strings
  property var weather: null
  property var locationInfo: null
  property string locationMode: "default" // "auto" | "custom" | "default"
  property bool useImperial: true
  property bool autoSync: false
  property bool loading: false
  property string errorText: ""
  property string lastSyncText: ""
  property bool editingLocation: false

  signal toggleUnit()
  signal toggleAutoSync()
  signal requestCurrentLocation()
  signal submitLocation(string query)

  function openLocationEditor() {
    locationInput.text = ""
    editingLocation = true
    locationInput.forceActiveFocus()
  }

  function closeLocationEditor() {
    editingLocation = false
    locationInput.focus = false
  }

  function commitLocation() {
    var q = String(locationInput.text || "").trim()
    if (!q) {
      closeLocationEditor()
      return
    }
    editingLocation = false
    locationInput.focus = false
    submitLocation(q)
  }

  function fmtTemp(cVal) {
    if (cVal === null || cVal === undefined || !isFinite(Number(cVal))) return "--"
    var val = root.useImperial ? Model.cToF(cVal) : Number(cVal)
    return Commons.I18n.formatNumber(Math.round(val)) + (root.useImperial ? root.strings.t("map.unit.f") : root.strings.t("map.unit.c"))
  }

  function fmtWind(kmh) {
    if (!isFinite(Number(kmh))) return "--"
    if (root.useImperial) {
      return root.strings.t("map.wind.mph").arg(Commons.I18n.formatNumber(Math.round(Model.kmhToMph(kmh))))
    }
    return root.strings.t("map.wind.kmh").arg(Commons.I18n.formatNumber(Math.round(Number(kmh))))
  }

  implicitHeight: contentCol.implicitHeight

  Column {
    id: contentCol
    width: parent.width
    spacing: Style.space(8)

    Row {
      id: topRow
      width: parent.width
      spacing: Style.space(10)

      RadarCanvas {
        id: radar
        width: Style.space(134)
        height: Style.space(134)
        windDeg: root.weather ? root.weather.windDeg : 0
        hasData: root.weather !== null
        accentColor: Commons.Color.accent
      }

      // Location + current conditions card
      Rectangle {
        width: topRow.width - radar.width - topRow.spacing
        height: Style.space(134)
        radius: Style.space(12)
        color: Util.mix(Commons.Color.background, Commons.Color.accent, 0.04)
        border.width: 1
        border.color: Util.alpha(Commons.Color.accent, 0.3)

        Column {
          anchors.fill: parent
          anchors.margins: Style.space(10)
          spacing: Style.space(6)

          // Sector title + location/auto/unit pill controls
          Row {
            id: locHeaderRow
            width: parent.width
            spacing: Style.space(4)

            Column {
              width: Math.max(60, locHeaderRow.width - locBtnsRow.width - locHeaderRow.spacing)
              spacing: 0

              PlainText {
                text: root.locationInfo && root.locationInfo.name
                  ? root.locationInfo.name.toUpperCase()
                  : (root.loading ? root.strings.t("map.locating") : "SECTOR UNKNOWN")
                color: Commons.Color.accent
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                elide: Text.ElideRight
                width: parent.width

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.editingLocation ? root.closeLocationEditor() : root.openLocationEditor()
                }
              }

              Row {
                spacing: Style.space(5)
                PlainText {
                  text: root.locationInfo && root.locationInfo.hasCoords
                    ? Model.formatCoords(root.locationInfo.lat, root.locationInfo.lon)
                    : "--.-°, --.-°"
                  color: Util.alpha(Commons.Color.foreground, 0.58)
                  font.pixelSize: Style.font.caption - 1
                }
                PlainText {
                  visible: root.locationMode === "auto" || root.locationMode === "custom"
                  text: root.locationMode === "auto"
                    ? "[" + root.strings.t("map.mode.auto") + "]"
                    : "[" + root.strings.t("map.mode.custom") + "]"
                  color: Util.alpha(Commons.Color.accent, 0.72)
                  font.pixelSize: Style.font.caption - 2
                  font.bold: true
                }
              }
            }

            Row {
              id: locBtnsRow
              spacing: Style.space(4)
              anchors.verticalCenter: parent.verticalCenter

              // Current location (GPS/IP auto) pill
              Rectangle {
                width: Style.space(24)
                height: Style.space(22)
                radius: height / 2
                color: autoLocMouse.containsMouse || root.locationMode === "auto"
                  ? Util.alpha(Commons.Color.accent, 0.25)
                  : Util.alpha(Commons.Color.accent, 0.1)
                border.width: 1
                border.color: root.locationMode === "auto"
                  ? Commons.Color.accent
                  : Util.alpha(Commons.Color.accent, 0.45)

                PlainText {
                  anchors.centerIn: parent
                  text: "\u{F01A4}"
                  color: Commons.Color.accent
                  font.pixelSize: Style.font.caption
                }

                MouseArea {
                  id: autoLocMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.closeLocationEditor()
                    root.requestCurrentLocation()
                  }
                }
              }

              // Specify custom location pill
              Rectangle {
                width: Style.space(24)
                height: Style.space(22)
                radius: height / 2
                color: editLocMouse.containsMouse || root.editingLocation
                  ? Util.alpha(Commons.Color.accent, 0.25)
                  : Util.alpha(Commons.Color.accent, 0.1)
                border.width: 1
                border.color: root.editingLocation
                  ? Commons.Color.accent
                  : Util.alpha(Commons.Color.accent, 0.45)

                PlainText {
                  anchors.centerIn: parent
                  text: "\u{F034E}"
                  color: Commons.Color.accent
                  font.pixelSize: Style.font.caption
                }

                MouseArea {
                  id: editLocMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.editingLocation ? root.closeLocationEditor() : root.openLocationEditor()
                }
              }

              // Unit toggle pill
              Rectangle {
                width: Style.space(52)
                height: Style.space(22)
                radius: height / 2
                color: unitMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.25) : Util.alpha(Commons.Color.accent, 0.1)
                border.width: 1
                border.color: Util.alpha(Commons.Color.accent, 0.48)

                PlainText {
                  anchors.centerIn: parent
                  text: root.useImperial ? "°F / °C" : "°C / °F"
                  color: Commons.Color.accent
                  font.pixelSize: Style.font.caption - 1
                  font.bold: true
                }

                MouseArea {
                  id: unitMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.toggleUnit()
                }
              }
            }
          }

          // Hero temp + condition
          Row {
            width: parent.width
            spacing: Style.space(10)

            PlainText {
              text: root.weather ? root.weather.icon : "\u{F0437}"
              color: Commons.Color.accent
              font.pixelSize: Style.font.display
              anchors.verticalCenter: parent.verticalCenter
            }

            Column {
              anchors.verticalCenter: parent.verticalCenter
              spacing: 0

              PlainText {
                text: root.weather ? root.fmtTemp(root.weather.tempC) : "--"
                color: Commons.Color.foreground
                font.pixelSize: Style.font.display
                font.bold: true
              }

              PlainText {
                text: root.errorText
                  ? root.errorText
                  : (root.weather ? root.strings.t(root.weather.conditionKey) : (root.loading ? root.strings.t("map.locating") : root.strings.t("map.unsynced")))
                color: root.errorText ? Commons.Color.urgent : Util.alpha(Commons.Color.foreground, 0.78)
                font.pixelSize: Style.font.caption
                font.bold: true
              }
            }
          }

          // Telemetry pill chips: WIND, HUM, RAD/PCP
          Row {
            width: parent.width
            spacing: Style.space(6)

            Rectangle {
              height: Style.space(22)
              width: (parent.width - Style.space(12)) / 3
              radius: height / 2
              color: Util.alpha(Commons.Color.accent, 0.08)
              border.width: 1
              border.color: Util.alpha(Commons.Color.accent, 0.28)
              PlainText {
                anchors.centerIn: parent
                text: "\u{F059D} " + (root.weather ? (root.fmtWind(root.weather.windKmh) + " " + root.weather.windDir) : "--")
                color: Commons.Color.foreground
                font.pixelSize: Style.font.caption - 1
                elide: Text.ElideRight
              }
            }

            Rectangle {
              height: Style.space(22)
              width: (parent.width - Style.space(12)) / 3
              radius: height / 2
              color: Util.alpha(Commons.Color.accent, 0.08)
              border.width: 1
              border.color: Util.alpha(Commons.Color.accent, 0.28)
              PlainText {
                anchors.centerIn: parent
                text: root.strings.t("map.hum") + " " + (root.weather ? root.strings.t("map.hum.pct").arg(Commons.I18n.formatNumber(root.weather.humidity)) : "--")
                color: Commons.Color.foreground
                font.pixelSize: Style.font.caption - 1
              }
            }

            Rectangle {
              height: Style.space(22)
              width: (parent.width - Style.space(12)) / 3
              radius: height / 2
              color: Util.alpha(Commons.Color.accent, 0.08)
              border.width: 1
              border.color: Util.alpha(Commons.Color.accent, 0.28)
              PlainText {
                anchors.centerIn: parent
                text: root.strings.t("map.precip") + " " + (root.weather ? root.strings.t("map.precip.mm").arg(Commons.I18n.formatNumber(root.weather.precipMm, 1)) : "--")
                color: Commons.Color.foreground
                font.pixelSize: Style.font.caption - 1
              }
            }
          }
        }
      }
    }

    // Inline location editor (replaces outlook label while editing)
    Rectangle {
      id: editorBar
      visible: root.editingLocation
      width: parent.width
      height: Style.space(28)
      radius: height / 2
      color: Util.mix(Commons.Color.background, Commons.Color.accent, 0.08)
      border.width: 1
      border.color: Commons.Color.accent

      Row {
        anchors.fill: parent
        anchors.leftMargin: Style.space(10)
        anchors.rightMargin: Style.space(4)
        spacing: Style.space(6)

        PlainText {
          text: "\u{F0349}"
          color: Commons.Color.accent
          font.pixelSize: Style.font.caption
          anchors.verticalCenter: parent.verticalCenter
        }

        Item {
          width: Math.max(80, editorBar.width - Style.space(166))
          height: parent.height

          PlainText {
            visible: !locationInput.text
            anchors.verticalCenter: parent.verticalCenter
            text: root.strings.t("map.locPlaceholder")
            color: Util.alpha(Commons.Color.foreground, 0.45)
            font.pixelSize: Style.font.caption
          }

          TextInput {
            id: locationInput
            anchors.fill: parent
            verticalAlignment: TextInput.AlignVCenter
            color: Commons.Color.foreground
            selectionColor: Commons.Color.accent
            selectedTextColor: Commons.Color.background
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            maximumLength: 64
            clip: true
            Keys.onReturnPressed: root.commitLocation()
            Keys.onEnterPressed: root.commitLocation()
            Keys.onEscapePressed: root.closeLocationEditor()
          }
        }

        // SET button
        Rectangle {
          width: setLbl.implicitWidth + Style.space(14)
          height: Style.space(20)
          radius: height / 2
          anchors.verticalCenter: parent.verticalCenter
          color: setMouse.containsMouse ? Commons.Color.accent : Util.alpha(Commons.Color.accent, 0.2)
          border.width: 1
          border.color: Commons.Color.accent

          PlainText {
            id: setLbl
            anchors.centerIn: parent
            text: root.strings.t("map.setButton")
            color: setMouse.containsMouse ? Commons.Color.background : Commons.Color.accent
            font.pixelSize: Style.font.caption - 1
            font.bold: true
          }

          MouseArea {
            id: setMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.commitLocation()
          }
        }

        // AUTO button
        Rectangle {
          width: autoLbl.implicitWidth + Style.space(12)
          height: Style.space(20)
          radius: height / 2
          anchors.verticalCenter: parent.verticalCenter
          color: autoBtnMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.28) : Util.alpha(Commons.Color.accent, 0.1)
          border.width: 1
          border.color: Util.alpha(Commons.Color.accent, 0.45)

          PlainText {
            id: autoLbl
            anchors.centerIn: parent
            text: root.strings.t("map.autoButton")
            color: Commons.Color.accent
            font.pixelSize: Style.font.caption - 1
            font.bold: true
          }

          MouseArea {
            id: autoBtnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              root.closeLocationEditor()
              root.requestCurrentLocation()
            }
          }
        }

        // Cancel button
        Rectangle {
          width: Style.space(20)
          height: Style.space(20)
          radius: height / 2
          anchors.verticalCenter: parent.verticalCenter
          color: cancelMouse.containsMouse ? Util.alpha(Commons.Color.foreground, 0.18) : "transparent"

          PlainText {
            anchors.centerIn: parent
            text: "\u{F0156}"
            color: Util.alpha(Commons.Color.foreground, 0.72)
            font.pixelSize: Style.font.caption - 1
          }

          MouseArea {
            id: cancelMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.closeLocationEditor()
          }
        }
      }
    }

    // 3-day outlook label (hidden while inline editor is open)
    PlainText {
      visible: !root.editingLocation
      text: root.strings.t("map.outlook")
      color: Util.alpha(Commons.Color.foreground, 0.72)
      font.pixelSize: Style.font.caption
      font.bold: true
    }

    Row {
      width: parent.width
      spacing: Style.space(8)

      Repeater {
        model: root.weather && root.weather.daily ? root.weather.daily : []

        delegate: Rectangle {
          required property var modelData
          width: (contentCol.width - Style.space(16)) / 3
          height: Style.space(64)
          radius: Style.space(10)
          color: Util.mix(Commons.Color.background, Commons.Color.accent, 0.04)
          border.width: 1
          border.color: Util.alpha(Commons.Color.accent, 0.24)

          Column {
            anchors.centerIn: parent
            spacing: Style.space(2)

            PlainText {
              anchors.horizontalCenter: parent.horizontalCenter
              text: modelData.date.slice(5)
              color: Util.alpha(Commons.Color.foreground, 0.7)
              font.pixelSize: Style.font.caption
              font.bold: true
            }

            Row {
              anchors.horizontalCenter: parent.horizontalCenter
              spacing: Style.space(6)
              PlainText {
                text: modelData.icon
                color: Commons.Color.accent
                font.pixelSize: Style.font.body
              }
              PlainText {
                text: root.fmtTemp(modelData.highC) + " / " + root.fmtTemp(modelData.lowC)
                color: Commons.Color.foreground
                font.pixelSize: Style.font.caption
                font.bold: true
              }
            }

            PlainText {
              anchors.horizontalCenter: parent.horizontalCenter
              text: "\u{F0597} " + Commons.I18n.formatNumber(Math.round(modelData.precipProb)) + "%"
              color: Util.alpha(Commons.Color.accent, 0.85)
              font.pixelSize: Style.font.caption - 1
            }
          }
        }
      }
    }

    // Bottom sync strip + opt-in AUTO SYNC switch
    Row {
      width: parent.width
      height: Style.space(24)

      PlainText {
        text: root.lastSyncText
          ? root.strings.t("map.sync").arg(root.lastSyncText)
          : root.strings.t("map.unsynced")
        color: Util.alpha(Commons.Color.foreground, 0.6)
        font.pixelSize: Style.font.caption
        width: parent.width - Style.space(132)
        anchors.verticalCenter: parent.verticalCenter
      }

      Row {
        spacing: Style.space(6)
        anchors.verticalCenter: parent.verticalCenter

        PlainText {
          text: root.strings.t("map.autoSync")
          color: root.autoSync ? Commons.Color.accent : Util.alpha(Commons.Color.foreground, 0.65)
          font.pixelSize: Style.font.caption
          font.bold: true
          anchors.verticalCenter: parent.verticalCenter
        }

        Rectangle {
          width: Style.space(34)
          height: Style.space(18)
          radius: height / 2
          color: root.autoSync ? Util.alpha(Commons.Color.accent, 0.35) : Util.alpha(Commons.Color.foreground, 0.14)
          border.width: 1
          border.color: root.autoSync ? Commons.Color.accent : Util.alpha(Commons.Color.foreground, 0.35)

          Rectangle {
            width: Style.space(12)
            height: Style.space(12)
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: root.autoSync ? parent.width - width - Style.space(3) : Style.space(3)
            color: root.autoSync ? Commons.Color.accent : Util.alpha(Commons.Color.foreground, 0.72)

            Behavior on x {
              NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
            }
          }

          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggleAutoSync()
          }
        }
      }
    }
  }
}
