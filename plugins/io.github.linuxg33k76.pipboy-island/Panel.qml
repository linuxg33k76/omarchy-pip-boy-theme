import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

Panel {
  id: root

  moduleName: "io.github.linuxg33k76.pipboy-island"
  ipcTarget: "io.github.linuxg33k76.pipboy-island"
  manageIpc: false

  property Item anchorItem: null
  property var hostWidget: null

  property string activeTab: "stat"
  property var telemetry: null
  property int healthScore: 100
  property string healthTier: "optimal"
  property int prevCpuTotal: 0
  property int prevCpuIdle: 0
  property bool hasPrevCpu: false

  property date nowDate: new Date()
  property var recentFiles: []
  property var radioApps: []

  property var locationInfo: null
  property string locationMode: "default" // "auto" | "custom" | "default"
  property bool customGeocodePending: false
  property var weather: null
  property bool weatherLoading: false
  property string weatherError: ""
  property string lastSyncText: ""
  property bool useImperial: true
  property bool unitOverridden: false
  property bool autoSync: false

  readonly property string pluginDir: {
    var url = String(Qt.resolvedUrl("."))
    if (url.indexOf("file://") === 0) url = url.slice(7)
    if (url.length > 1 && url.charAt(url.length - 1) === "/") url = url.slice(0, -1)
    return url
  }
  readonly property string telemetryScript: pluginDir + "/scripts/telemetry.py"
  readonly property string recentFilesScript: pluginDir + "/scripts/recent_files.py"
  readonly property string mediaAppsScript: pluginDir + "/scripts/media_apps.py"
  readonly property string saveLocationScript: pluginDir + "/scripts/save_location.py"
  readonly property string savedLocationPath: Quickshell.env("HOME") + "/.local/state/omarchy/pipboy-island-location.json"
  readonly property string weatherConfigPath: Quickshell.env("HOME") + "/.local/state/omarchy/settings/weather.json"
  readonly property string userAgent: "omarchy-shell (+https://github.com/omacom/omarchy)"

  readonly property color accentColor: {
    if (activeTab === "stat") {
      if (healthTier === "critical") return Commons.Color.urgent
      if (healthTier === "elevated") return Commons.Color.warning
    }
    return Commons.Color.accent
  }

  readonly property int activeTabIndex: Math.max(0, Model.TABS.indexOf(Model.normalizeTab(activeTab)))

  readonly property string pillMetric: {
    var t = Model.normalizeTab(activeTab)
    if (t === "data") {
      return nowDate.toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), "MMM d").toUpperCase()
    }
    if (t === "inv") {
      return Commons.I18n.formatNumber(recentFiles.length)
    }
    if (t === "radio") {
      return Commons.I18n.formatNumber(radioApps.length)
    }
    if (t === "map") {
      if (!weather) return "--"
      var temp = useImperial ? Model.cToF(weather.tempC) : weather.tempC
      return Commons.I18n.formatNumber(Math.round(temp)) + (useImperial ? i18n.t("map.unit.f") : i18n.t("map.unit.c"))
    }
    return Commons.I18n.formatNumber(healthScore) + "%"
  }

  readonly property var tabModel: [
    { id: "stat", label: i18n.t("tab.stat") },
    { id: "data", label: i18n.t("tab.data") },
    { id: "inv", label: i18n.t("tab.inv") },
    { id: "map", label: i18n.t("tab.map") },
    { id: "radio", label: i18n.t("tab.radio") }
  ]

  Commons.Translations {
    id: i18n
    directory: Qt.resolvedUrl("i18n")
  }

  ShellIpc {
    target: root.ipcTarget

    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function tab(name: string): void {
      root.selectTab(name)
      root.open()
    }
  }

  function selectTab(name) {
    var next = Model.normalizeTab(name)
    activeTab = next
    refreshActiveTab()
  }

  function cycleTab(delta) {
    selectTab(Model.stepTab(activeTab, delta))
  }

  function refreshActiveTab() {
    var t = Model.normalizeTab(activeTab)
    if (t === "stat") runTelemetry()
    else if (t === "data") nowDate = new Date()
    else if (t === "inv") runRecentFiles()
    else if (t === "map") syncWeather()
    else if (t === "radio") runMediaApps()
  }

  function runMediaApps() {
    if (mediaProc.running) return
    mediaProc.command = ["python3", root.mediaAppsScript]
    mediaProc.running = true
  }

  function launchMediaApp(entry) {
    if (!entry) return
    if (entry.kind === "tui" && Model.isSafeCommandName(entry.exec)) {
      Quickshell.execDetached(["omarchy-launch-tui", entry.exec])
      root.close()
    } else if (Model.isSafeDesktopId(entry.desktopId)) {
      Quickshell.execDetached(["gtk-launch", entry.desktopId])
      root.close()
    }
  }

  function runTelemetry() {
    if (telemetryProc.running) return
    var args = ["python3", root.telemetryScript]
    if (root.hasPrevCpu) {
      args.push(String(root.prevCpuTotal))
      args.push(String(root.prevCpuIdle))
    }
    telemetryProc.command = args
    telemetryProc.running = true
  }

  function runRecentFiles() {
    if (recentProc.running) return
    recentProc.command = ["python3", root.recentFilesScript]
    recentProc.running = true
  }

  function saveLocationPreference(args) {
    if (saveLocationProc.running) return
    saveLocationProc.command = ["python3", root.saveLocationScript].concat(args)
    saveLocationProc.running = true
  }

  function useCurrentLocation() {
    root.locationMode = "auto"
    root.customGeocodePending = false
    root.weatherError = ""
    root.weatherLoading = true
    saveLocationPreference(["auto"])
    fetchGeoIp()
  }

  function setCustomLocation(rawQuery) {
    var parsed = Model.parseLocationQuery(rawQuery)
    if (!parsed) {
      root.weatherError = i18n.t("map.locNotFound")
      return
    }
    root.weatherError = ""
    root.weatherLoading = true
    if (parsed.type === "coords") {
      var loc = {
        name: parsed.name,
        country: "",
        hasCoords: true,
        lat: parsed.lat,
        lon: parsed.lon
      }
      root.locationMode = "custom"
      root.customGeocodePending = false
      root.applyLocation(loc)
      saveLocationPreference(["custom", loc.name, "", String(loc.lat), String(loc.lon)])
      fetchForecast(loc.lat, loc.lon)
    } else {
      root.customGeocodePending = true
      fetchGeocode(parsed.query)
    }
  }

  function syncWeather() {
    if (weatherLoading) return
    weatherError = ""
    weatherLoading = true
    root.customGeocodePending = false
    savedLocationFile.reload()
    if (root.locationMode === "auto") {
      fetchGeoIp()
      return
    }
    if (root.locationMode === "custom" && locationInfo && locationInfo.hasCoords) {
      fetchForecast(locationInfo.lat, locationInfo.lon)
      return
    }
    locationFile.reload()
    if (locationInfo && locationInfo.hasCoords) {
      fetchForecast(locationInfo.lat, locationInfo.lon)
    } else if (locationInfo && locationInfo.name) {
      fetchGeocode(locationInfo.name)
    } else {
      fetchGeoIp()
    }
  }

  function fetchGeoIp() {
    if (geoProc.running) return
    geoProc.command = ["curl", "-fsSL", "-A", root.userAgent, "--max-time", "6", "--max-filesize", "65536", "https://geo.omarchy.org/"]
    geoProc.running = true
  }

  property string geocodeHint: ""

  function fetchGeocode(query) {
    if (geocodeProc.running) return
    root.geocodeHint = String(query || "").trim()
    var cleaned = root.geocodeHint.split(",")[0].trim()
    var url = "https://geocoding-api.open-meteo.com/v1/search?name=" + encodeURIComponent(cleaned) + "&count=10&language=en&format=json"
    geocodeProc.command = ["curl", "-fsSL", "-A", root.userAgent, "--max-time", "6", "--max-filesize", "65536", url]
    geocodeProc.running = true
  }

  function fetchForecast(lat, lon) {
    if (weatherProc.running) return
    var url = "https://api.open-meteo.com/v1/forecast"
      + "?latitude=" + encodeURIComponent(String(lat))
      + "&longitude=" + encodeURIComponent(String(lon))
      + "&current=temperature_2m,relative_humidity_2m,precipitation,weather_code,wind_speed_10m,wind_direction_10m,is_day"
      + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max"
      + "&timezone=auto&forecast_days=4"
    weatherProc.command = ["curl", "-fsSL", "-A", root.userAgent, "--max-time", "6", "--max-filesize", "65536", url]
    weatherProc.running = true
  }

  function applyLocation(loc) {
    if (!loc) return
    root.locationInfo = loc
    if (!root.unitOverridden && loc.country) {
      root.useImperial = Model.shouldUseImperial(loc.country)
    }
  }

  function openSafePath(targetPath) {
    if (!Model.isSafeAbsolutePath(targetPath)) return
    Quickshell.execDetached(["xdg-open", targetPath])
    root.close()
  }

  onOpenedChanged: {
    if (opened) {
      nowDate = new Date()
      refreshActiveTab()
      if (!telemetry) runTelemetry()
    }
  }

  Component.onCompleted: {
    runTelemetry()
    runRecentFiles()
    runMediaApps()
  }

  // Timers stay stopped when idle
  Timer {
    id: statTimer
    interval: 2500
    repeat: true
    running: root.opened && root.activeTab === "stat"
    onTriggered: root.runTelemetry()
  }

  Timer {
    id: clockTimer
    interval: 1000
    repeat: true
    running: root.opened && root.activeTab === "data"
    onTriggered: root.nowDate = new Date()
  }

  Timer {
    id: weatherTimer
    interval: 900000
    repeat: true
    running: root.autoSync
    onTriggered: root.syncWeather()
  }

  FileView {
    id: savedLocationFile
    path: root.savedLocationPath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var saved = Model.parseSavedLocation(text())
      if (!saved) {
        root.locationMode = "default"
        return
      }
      root.locationMode = saved.mode
      if (saved.mode === "custom" && saved.loc) {
        root.applyLocation(saved.loc)
      }
    }
    onLoadFailed: {
      root.locationMode = "default"
    }
  }

  FileView {
    id: locationFile
    path: root.weatherConfigPath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      if (root.locationMode === "auto" || root.locationMode === "custom") return
      var parsed = Model.parseLocationFile(text())
      if (!parsed) return
      // Keep already-resolved coordinates when weather.json only holds the same city name.
      if (!parsed.hasCoords && root.locationInfo && root.locationInfo.hasCoords &&
          parsed.name.toLowerCase() === String(root.locationInfo.name || "").toLowerCase()) {
        return
      }
      root.applyLocation(parsed)
    }
    onLoadFailed: {}
  }

  Process {
    id: saveLocationProc
  }

  Process {
    id: telemetryProc
    stdout: StdioCollector {
      onStreamFinished: {
        var parsed = Model.parseTelemetry(this.text)
        if (!parsed) return
        root.telemetry = parsed
        root.prevCpuTotal = parsed.cpuTotalTicks
        root.prevCpuIdle = parsed.cpuIdleTicks
        root.hasPrevCpu = parsed.cpuTotalTicks > 0
        root.healthScore = Model.computeHealthScore(parsed)
        root.healthTier = Model.healthTierFor(root.healthScore)
      }
    }
  }

  Process {
    id: recentProc
    stdout: StdioCollector {
      onStreamFinished: {
        root.recentFiles = Model.parseRecentFiles(this.text)
      }
    }
  }

  Process {
    id: mediaProc
    stdout: StdioCollector {
      onStreamFinished: {
        root.radioApps = Model.parseMediaApps(this.text)
      }
    }
  }

  Process {
    id: geoProc
    stdout: StdioCollector {
      onStreamFinished: {
        var parsed = Model.parseLocationFile(this.text)
        if (parsed && parsed.hasCoords) {
          root.applyLocation(parsed)
          root.fetchForecast(parsed.lat, parsed.lon)
        } else {
          root.weatherLoading = false
          root.weatherError = i18n.t("map.error")
        }
      }
    }
    onExited: function(code) {
      if (code !== 0) {
        root.weatherLoading = false
        root.weatherError = i18n.t("map.error")
      }
    }
  }

  Process {
    id: geocodeProc
    stdout: StdioCollector {
      onStreamFinished: {
        var wasCustom = root.customGeocodePending
        root.customGeocodePending = false
        var parsed = Model.parseGeocodeResponse(this.text, root.geocodeHint)
        if (parsed && parsed.hasCoords) {
          root.applyLocation(parsed)
          if (wasCustom) {
            root.locationMode = "custom"
            root.saveLocationPreference(["custom", parsed.name, parsed.country || "", String(parsed.lat), String(parsed.lon)])
          }
          root.fetchForecast(parsed.lat, parsed.lon)
        } else if (wasCustom) {
          root.weatherLoading = false
          root.weatherError = i18n.t("map.locNotFound")
        } else {
          root.fetchGeoIp()
        }
      }
    }
    onExited: function(code) {
      if (code !== 0) {
        if (root.customGeocodePending) {
          root.customGeocodePending = false
          root.weatherLoading = false
          root.weatherError = i18n.t("map.locNotFound")
        } else {
          root.fetchGeoIp()
        }
      }
    }
  }

  Process {
    id: weatherProc
    stdout: StdioCollector {
      onStreamFinished: {
        var today = Model.dateKey(root.nowDate.getFullYear(), root.nowDate.getMonth(), root.nowDate.getDate())
        var parsed = Model.parseOpenMeteo(this.text, today)
        root.weatherLoading = false
        if (parsed) {
          root.weather = parsed
          root.weatherError = ""
          var now = new Date()
          root.lastSyncText = now.toLocaleTimeString(Qt.locale(Commons.I18n.formatLocale), "HH:mm")
        } else {
          root.weatherError = i18n.t("map.error")
        }
      }
    }
    onExited: function(code) {
      if (code !== 0) {
        root.weatherLoading = false
        root.weatherError = i18n.t("map.error")
      }
    }
  }

  PipBoyWindow {
    id: hud
    open: root.opened
    editingInput: root.activeTab === "map" && mapView.editingLocation
    bar: root.bar
    anchorItem: root.anchorItem
    owner: root.hostWidget || root
    accentColor: root.accentColor
    desiredWidth: Style.space(580)
    desiredHeight: hudCol.implicitHeight + Style.space(42)
    onCloseRequested: root.close()

    PanelKeyCatcher {
      anchors.fill: parent
      blocked: root.activeTab === "map" && mapView.editingLocation
      onCloseRequested: root.close()
      onMoveRequested: function(dx, dy) {
        if (dx !== 0) {
          root.cycleTab(dx)
        } else if (dy !== 0 && root.activeTab === "inv") {
          invView.moveSelection(dy)
        } else if (dy !== 0 && root.activeTab === "radio") {
          radioView.moveSelection(dy)
        } else if (dy !== 0 && root.activeTab === "data") {
          dataView.shiftMonth(dy)
        }
      }
      onActivateRequested: {
        if (root.activeTab === "inv") invView.activateSelected()
        else if (root.activeTab === "radio") radioView.activateSelected()
      }
      onTextKey: function(t) {
        if (t === "1") root.selectTab("stat")
        else if (t === "2") root.selectTab("data")
        else if (t === "3") root.selectTab("inv")
        else if (t === "4") root.selectTab("map")
        else if (t === "5") root.selectTab("radio")
        else if (t === "r" || t === "R") root.refreshActiveTab()
        else if (t === "t" || t === "T") {
          if (root.activeTab === "data") dataView.jumpToday()
        } else if (t === "u" || t === "U") {
          if (root.activeTab === "map") {
            root.unitOverridden = true
            root.useImperial = !root.useImperial
          }
        } else if (t === "l" || t === "L") {
          if (root.activeTab === "map") {
            mapView.openLocationEditor()
          }
        } else if (t === "[") {
          if (root.activeTab === "data") dataView.shiftMonth(-1)
          else root.cycleTab(-1)
        } else if (t === "]") {
          if (root.activeTab === "data") dataView.shiftMonth(1)
          else root.cycleTab(1)
        } else if (t === "\t") {
          root.cycleTab(1)
        }
      }

      Column {
        id: hudCol
        width: parent.width
        spacing: Style.space(8)

        // Header strip
        Row {
          width: parent.width
          height: Style.space(22)
          spacing: Style.space(8)

          Rectangle {
            width: Style.space(8)
            height: Style.space(8)
            radius: width / 2
            color: root.accentColor
            anchors.verticalCenter: parent.verticalCenter
          }

          PlainText {
            text: i18n.t("header.title")
            color: root.accentColor
            font.pixelSize: Style.font.bodySmall
            font.bold: true
            font.letterSpacing: 1.0
            anchors.verticalCenter: parent.verticalCenter
          }

          Item {
            width: Math.max(Style.space(8), parent.width - Style.space(310))
            height: 1
          }

          PlainText {
            text: i18n.t("header.hints")
            color: Util.alpha(Commons.Color.foreground, 0.5)
            font.pixelSize: Style.font.caption - 1
            anchors.verticalCenter: parent.verticalCenter
          }

          Rectangle {
            width: refreshRow.implicitWidth + Style.space(14)
            height: Style.space(20)
            radius: height / 2
            color: refreshMouse.containsMouse ? Util.alpha(root.accentColor, 0.24) : Util.alpha(root.accentColor, 0.1)
            border.width: 1
            border.color: Util.alpha(root.accentColor, 0.45)
            anchors.verticalCenter: parent.verticalCenter

            Row {
              id: refreshRow
              anchors.centerIn: parent
              spacing: Style.space(4)

              PlainText {
                text: "\u{F0450}"
                color: root.accentColor
                font.pixelSize: Style.font.caption - 1
              }
              PlainText {
                text: i18n.t("header.refresh")
                color: root.accentColor
                font.pixelSize: Style.font.caption - 1
                font.bold: true
              }
            }

            MouseArea {
              id: refreshMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.refreshActiveTab()
            }
          }
        }

        // Authentic stepped Pip-Boy tab rail
        PipBoyTabRail {
          width: parent.width
          tabs: root.tabModel
          currentIndex: root.activeTabIndex
          lineColor: root.accentColor
          onTabSelected: function(idx) {
            if (idx >= 0 && idx < Model.TABS.length) root.selectTab(Model.TABS[idx])
          }
        }

        // Active tab content
        Item {
          width: parent.width
          implicitHeight: {
            if (root.activeTab === "data") return dataView.implicitHeight
            if (root.activeTab === "inv") return invView.implicitHeight
            if (root.activeTab === "map") return mapView.implicitHeight
            if (root.activeTab === "radio") return radioView.implicitHeight
            return statView.implicitHeight
          }

          StatView {
            id: statView
            visible: root.activeTab === "stat"
            width: parent.width
            strings: i18n
            telemetry: root.telemetry
            healthScore: root.healthScore
            healthTier: root.healthTier
          }

          DataView {
            id: dataView
            visible: root.activeTab === "data"
            width: parent.width
            strings: i18n
            nowDate: root.nowDate
          }

          InvView {
            id: invView
            visible: root.activeTab === "inv"
            width: parent.width
            strings: i18n
            items: root.recentFiles
            onOpenPath: function(path) { root.openSafePath(path) }
          }

          MapView {
            id: mapView
            visible: root.activeTab === "map"
            width: parent.width
            strings: i18n
            weather: root.weather
            locationInfo: root.locationInfo
            locationMode: root.locationMode
            useImperial: root.useImperial
            autoSync: root.autoSync
            loading: root.weatherLoading
            errorText: root.weatherError
            lastSyncText: root.lastSyncText
            onToggleUnit: {
              root.unitOverridden = true
              root.useImperial = !root.useImperial
            }
            onToggleAutoSync: {
              root.autoSync = !root.autoSync
              if (root.autoSync && !root.weather) root.syncWeather()
            }
            onRequestCurrentLocation: root.useCurrentLocation()
            onSubmitLocation: function(query) { root.setCustomLocation(query) }
          }

          RadioView {
            id: radioView
            visible: root.activeTab === "radio"
            width: parent.width
            strings: i18n
            items: root.radioApps
            onLaunchApp: function(entry) { root.launchMediaApp(entry) }
          }
        }

        // 3-block Fallout status footer
        Row {
          width: parent.width
          spacing: Style.space(6)

          // HP block
          Rectangle {
            width: (parent.width - Style.space(12)) * 0.28
            height: Style.space(24)
            radius: Style.space(7)
            color: Util.alpha(root.accentColor, 0.12)
            border.width: 1
            border.color: Util.alpha(root.accentColor, 0.36)

            PlainText {
              anchors.centerIn: parent
              text: i18n.t("footer.hp").arg(Commons.I18n.formatNumber(root.healthScore))
              color: root.accentColor
              font.pixelSize: Style.font.caption
              font.bold: true
            }
          }

          // CND block
          Rectangle {
            width: (parent.width - Style.space(12)) * 0.44
            height: Style.space(24)
            radius: Style.space(7)
            color: Util.alpha(root.accentColor, 0.08)
            border.width: 1
            border.color: Util.alpha(root.accentColor, 0.3)

            Row {
              anchors.centerIn: parent
              spacing: Style.space(8)

              PlainText {
                text: i18n.t("footer.cnd")
                color: Util.alpha(Commons.Color.foreground, 0.85)
                font.pixelSize: Style.font.caption
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter
              }

              SegmentedBar {
                width: Style.space(96)
                height: Style.space(6)
                segments: 8
                value: root.healthScore
                fillColor: root.accentColor
                anchors.verticalCenter: parent.verticalCenter
              }
            }
          }

          // AP block (battery % or free RAM %)
          Rectangle {
            width: (parent.width - Style.space(12)) * 0.28
            height: Style.space(24)
            radius: Style.space(7)
            color: Util.alpha(Commons.Color.accent, 0.12)
            border.width: 1
            border.color: Util.alpha(Commons.Color.accent, 0.36)

            PlainText {
              anchors.centerIn: parent
              text: i18n.t("footer.ap").arg(Commons.I18n.formatNumber(Model.computeApScore(root.telemetry)))
              color: Commons.Color.accent
              font.pixelSize: Style.font.caption
              font.bold: true
            }
          }
        }
      }
    }
  }
}
