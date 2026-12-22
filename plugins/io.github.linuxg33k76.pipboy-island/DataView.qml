import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Model.js" as Model

Item {
  id: root

  required property var strings
  property date nowDate: new Date()
  property int viewYear: nowDate.getFullYear()
  property int viewMonth: nowDate.getMonth()

  readonly property var activeLocale: Qt.locale(Commons.I18n.formatLocale)
  readonly property int weekStartJs: {
    // Qt.Sunday = 7, Qt.Monday = 1 ... Qt.Saturday = 6
    var qtDay = activeLocale.firstDayOfWeek
    return qtDay === 7 ? 0 : qtDay
  }
  readonly property string todayKey: Model.dateKey(nowDate.getFullYear(), nowDate.getMonth(), nowDate.getDate())
  readonly property var weeks: Model.monthGrid(viewYear, viewMonth, weekStartJs, todayKey)
  readonly property var dayHeaders: Model.weekdayOrder(weekStartJs)
  readonly property string monthTitle: activeLocale.monthName(viewMonth, Locale.LongFormat).toUpperCase() + " " + Commons.I18n.formatNumber(viewYear).replace(/,/g, "")

  function shiftMonth(delta) {
    var next = Model.stepMonth(viewYear, viewMonth, delta)
    viewYear = next.year
    viewMonth = next.month
  }

  function jumpToday() {
    viewYear = nowDate.getFullYear()
    viewMonth = nowDate.getMonth()
  }

  implicitHeight: contentCol.implicitHeight

  Column {
    id: contentCol
    width: parent.width
    spacing: Style.space(8)

    // Chrono hero strip
    Rectangle {
      width: parent.width
      height: Style.space(48)
      radius: Style.space(12)
      color: Util.mix(Commons.Color.background, Commons.Color.accent, 0.06)
      border.width: 1
      border.color: Util.alpha(Commons.Color.accent, 0.35)

      Row {
        anchors.fill: parent
        anchors.leftMargin: Style.space(12)
        anchors.rightMargin: Style.space(12)

        Column {
          width: parent.width * 0.58
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(1)

          PlainText {
            text: root.nowDate.toLocaleDateString(root.activeLocale, "dddd, MMM d yyyy").toUpperCase()
            color: Commons.Color.accent
            font.pixelSize: Style.font.body
            font.bold: true
            elide: Text.ElideRight
            width: parent.width
          }

          PlainText {
            text: root.strings.t("data.week").arg(Commons.I18n.formatNumber(Model.isoWeek(root.nowDate)))
              + " · "
              + root.strings.t("data.day")
                  .arg(Commons.I18n.formatNumber(Model.dayOfYear(root.nowDate)))
                  .arg(Commons.I18n.formatNumber(Model.daysInYear(root.nowDate.getFullYear())))
            color: Util.alpha(Commons.Color.foreground, 0.72)
            font.pixelSize: Style.font.caption
          }
        }

        PlainText {
          width: parent.width * 0.42
          anchors.verticalCenter: parent.verticalCenter
          horizontalAlignment: Text.AlignRight
          text: root.nowDate.toLocaleTimeString(root.activeLocale, "HH:mm:ss")
          color: Commons.Color.foreground
          font.pixelSize: Style.font.heading
          font.bold: true
        }
      }
    }

    // Calendar card
    Rectangle {
      id: calCard
      width: parent.width
      height: calInner.implicitHeight + Style.space(16)
      radius: Style.space(12)
      color: Util.mix(Commons.Color.background, Commons.Color.accent, 0.03)
      border.width: 1
      border.color: Util.alpha(Commons.Color.accent, 0.25)

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: function(wheel) {
          if (wheel.angleDelta.y > 0) root.shiftMonth(-1)
          else if (wheel.angleDelta.y < 0) root.shiftMonth(1)
        }
      }

      Column {
        id: calInner
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: Style.space(8)
        spacing: Style.space(4)

        // Month controls
        Row {
          width: parent.width
          height: Style.space(26)

          PlainText {
            text: root.monthTitle
            color: Commons.Color.foreground
            font.pixelSize: Style.font.bodySmall
            font.bold: true
            width: parent.width - Style.space(122)
            anchors.verticalCenter: parent.verticalCenter
          }

          Row {
            spacing: Style.space(4)
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
              width: Style.space(26)
              height: Style.space(22)
              radius: height / 2
              color: prevMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.24) : Util.alpha(Commons.Color.accent, 0.08)
              border.width: 1
              border.color: Util.alpha(Commons.Color.accent, 0.4)

              PlainText {
                anchors.centerIn: parent
                text: "\u{F0141}"
                color: Commons.Color.accent
                font.pixelSize: Style.font.bodySmall
              }

              MouseArea {
                id: prevMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.shiftMonth(-1)
              }
            }

            Rectangle {
              width: todayBtnLbl.implicitWidth + Style.space(14)
              height: Style.space(22)
              radius: height / 2
              color: todayMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.24) : Util.alpha(Commons.Color.accent, 0.08)
              border.width: 1
              border.color: Util.alpha(Commons.Color.accent, 0.4)

              PlainText {
                id: todayBtnLbl
                anchors.centerIn: parent
                text: root.strings.t("data.today")
                color: Commons.Color.accent
                font.pixelSize: Style.font.caption
                font.bold: true
              }

              MouseArea {
                id: todayMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.jumpToday()
              }
            }

            Rectangle {
              width: Style.space(26)
              height: Style.space(22)
              radius: height / 2
              color: nextMouse.containsMouse ? Util.alpha(Commons.Color.accent, 0.24) : Util.alpha(Commons.Color.accent, 0.08)
              border.width: 1
              border.color: Util.alpha(Commons.Color.accent, 0.4)

              PlainText {
                anchors.centerIn: parent
                text: "\u{F0142}"
                color: Commons.Color.accent
                font.pixelSize: Style.font.bodySmall
              }

              MouseArea {
                id: nextMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.shiftMonth(1)
              }
            }
          }
        }

        // Weekday header row
        Row {
          width: parent.width
          height: Style.space(18)

          PlainText {
            width: Style.space(30)
            text: "WK"
            color: Util.alpha(Commons.Color.foreground, 0.45)
            font.pixelSize: Style.font.caption - 1
            horizontalAlignment: Text.AlignHCenter
          }

          Repeater {
            model: root.dayHeaders
            delegate: PlainText {
              required property int modelData
              width: (calInner.width - Style.space(30)) / 7
              // Qt Locale.dayName expects 1=Mon..7=Sun
              text: root.activeLocale.dayName(modelData === 0 ? 7 : modelData, Locale.ShortFormat).slice(0, 2).toUpperCase()
              color: Util.alpha(Commons.Color.accent, 0.8)
              font.pixelSize: Style.font.caption
              font.bold: true
              horizontalAlignment: Text.AlignHCenter
            }
          }
        }

        // 6-week grid
        Repeater {
          model: root.weeks

          delegate: Row {
            required property var modelData
            width: calInner.width
            height: Style.space(21)

            PlainText {
              width: Style.space(30)
              height: parent.height
              verticalAlignment: Text.AlignVCenter
              horizontalAlignment: Text.AlignHCenter
              text: Commons.I18n.formatNumber(modelData.week)
              color: Util.alpha(Commons.Color.foreground, 0.42)
              font.pixelSize: Style.font.caption - 1
            }

            Repeater {
              model: modelData.days

              delegate: Item {
                required property var modelData
                width: (calInner.width - Style.space(30)) / 7
                height: Style.space(21)

                Rectangle {
                  anchors.centerIn: parent
                  width: Math.min(parent.width - Style.space(4), Style.space(32))
                  height: Style.space(19)
                  radius: height / 2
                  color: modelData.isToday ? Commons.Color.accent : "transparent"

                  PlainText {
                    anchors.centerIn: parent
                    text: Commons.I18n.formatNumber(modelData.day)
                    font.pixelSize: Style.font.caption
                    font.bold: modelData.isToday
                    color: modelData.isToday
                      ? Commons.Color.background
                      : (modelData.inMonth ? Commons.Color.foreground : Util.alpha(Commons.Color.foreground, 0.28))
                  }
                }
              }
            }
          }
        }
      }
    }

    // Year progress footer bar
    Row {
      width: parent.width
      spacing: Style.space(10)

      PlainText {
        text: root.strings.t("data.yearProgress")
        color: Util.alpha(Commons.Color.foreground, 0.72)
        font.pixelSize: Style.font.caption
        font.bold: true
        anchors.verticalCenter: parent.verticalCenter
      }

      SegmentedBar {
        width: parent.width - Style.space(150)
        height: Style.space(7)
        segments: 20
        value: Model.yearProgressPercent(root.nowDate)
        fillColor: Commons.Color.accent
        anchors.verticalCenter: parent.verticalCenter
      }

      PlainText {
        text: Commons.I18n.formatNumber(Model.yearProgressPercent(root.nowDate)) + "%"
        color: Commons.Color.accent
        font.pixelSize: Style.font.caption
        font.bold: true
        anchors.verticalCenter: parent.verticalCenter
      }
    }
  }
}
