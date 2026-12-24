const assert = require("assert")
const M = require("../Model.js")

// UI safety / sanitization
assert.strictEqual(M.sanitizeText('<img src="x">  hello\nworld'), "&lt;img src=\"x\"&gt; hello world")
assert.strictEqual(M.sanitizeText("a & b < c > d"), "a &amp; b &lt; c &gt; d")
assert.ok(M.sanitizeText("x".repeat(200), 20).length <= 20)
assert.strictEqual(M.cleanPlainText("bad\u0007name\tfile.txt"), "bad name file.txt")
assert.strictEqual(M.isSafeAbsolutePath("/home/user/doc.txt"), true)
assert.strictEqual(M.isSafeAbsolutePath("relative/doc.txt"), false)
assert.strictEqual(M.isSafeAbsolutePath("/bad\npath"), false)
assert.strictEqual(M.parentDirOf("/home/user/doc.txt"), "/home/user")

// Tabs
assert.strictEqual(M.normalizeTab("MAP"), "map")
assert.strictEqual(M.normalizeTab("invalid"), "stat")
assert.strictEqual(M.stepTab("stat", 1), "data")
assert.strictEqual(M.stepTab("stat", -1), "radio")
assert.strictEqual(M.stepTab("radio", 1), "stat")

// STAT
const t = M.parseTelemetry(JSON.stringify({
  cpuPercent: 120, memTotalBytes: 1000, memUsedBytes: 800,
  diskTotalBytes: 1000, diskUsedBytes: 900,
  hasBattery: true, batteryPercent: 15, batteryStatus: "Discharging",
  tempC: 85, uptimeSeconds: 90061, kernel: "7.3\u0000", arch: "x86_64"
}))
assert.strictEqual(t.cpuPercent, 100)
assert.strictEqual(t.memPercent, 80)
assert.strictEqual(t.diskPercent, 90)
assert.ok(M.computeHealthScore(t) < 60)
assert.strictEqual(M.healthTierFor(90), "optimal")
assert.strictEqual(M.healthTierFor(70), "nominal")
assert.strictEqual(M.healthTierFor(45), "elevated")
assert.strictEqual(M.healthTierFor(20), "critical")
assert.strictEqual(M.metricSeverity(90), "urgent")
assert.strictEqual(M.metricSeverity(70), "warning")
assert.strictEqual(M.metricSeverity(20), "accent")
assert.strictEqual(M.formatUptime(90061), "1d 1h")
assert.strictEqual(M.formatBatteryEta(20100), "5h 35m")
assert.strictEqual(M.formatBatteryEta(125), "2m")
assert.strictEqual(M.formatBatteryEta(30), "<1m")
assert.strictEqual(M.formatBatteryEta(0), "")
const tEta = M.parseTelemetry({ hasBattery: true, batteryPercent: 65, batteryStatus: "Discharging", batteryEtaSeconds: 20100 })
assert.strictEqual(tEta.batteryEtaSeconds, 20100)
const tAc = M.parseTelemetry({ hasBattery: false, batteryPercent: 100, batteryStatus: "AC", batteryEtaSeconds: 20100 })
assert.strictEqual(tAc.batteryEtaSeconds, null)
assert.strictEqual(M.formatBytes(1536), "1.5 KB")

// DATA
const grid = M.monthGrid(2026, 11, 0, "2026-12-22")
assert.strictEqual(grid.length, 6)
assert.strictEqual(grid[0].days.length, 7)
const foundToday = grid.some(w => w.days.some(d => d.key === "2026-12-22" && d.isToday))
assert.strictEqual(foundToday, true)
assert.deepStrictEqual(M.stepMonth(2026, 11, 1), { year: 2027, month: 0 })
assert.deepStrictEqual(M.stepMonth(2026, 0, -1), { year: 2025, month: 11 })
assert.strictEqual(M.daysInYear(2024), 366)
assert.strictEqual(M.daysInYear(2026), 365)

// INV
const files = M.parseRecentFiles({
  items: [
    { path: "/home/u/a.png", name: "<img>.png", sizeBytes: 512, mtime: 100 },
    { path: "relative/bad.txt", name: "bad.txt", sizeBytes: 10, mtime: 200 },
    { path: "/home/u/a.png", name: "dup.png", sizeBytes: 10, mtime: 300 },
    { path: "/home/u/b.py", name: "b.py", sizeBytes: 1024, mtime: 50 }
  ]
})
assert.strictEqual(files.length, 2)
assert.strictEqual(files[0].icon, "\u{F02E9}")
assert.strictEqual(files[1].icon, "\u{F0169}")
assert.strictEqual(M.totalSizeBytes(files), 1536)

// MAP
const loc = M.parseLocationFile('{"name":"Denver"}')
assert.deepStrictEqual(loc, { name: "Denver", country: "", hasCoords: false, lat: null, lon: null })
const geo = M.parseGeocodeResponse({ results: [{ name: "Denver", country_code: "US", latitude: 39.74, longitude: -104.99 }] })
assert.strictEqual(geo.hasCoords, true)
const geoState = M.parseGeocodeResponse({
  results: [
    { name: "Forsyth", admin1: "Georgia", country_code: "US", latitude: 33.03, longitude: -83.94 },
    { name: "Forsyth", admin1: "Montana", country_code: "US", latitude: 46.27, longitude: -106.68 }
  ]
}, "forsyth, mt")
assert.strictEqual(geoState.name, "Forsyth, MT")
assert.strictEqual(geoState.lat, 46.27)
assert.deepStrictEqual(M.parseSavedLocation('{"mode":"auto"}'), { mode: "auto", loc: null })
const savedCustom = M.parseSavedLocation('{"mode":"custom","name":"Bozeman, MT","country":"US","latitude":45.68,"longitude":-111.04}')
assert.strictEqual(savedCustom.mode, "custom")
assert.strictEqual(savedCustom.loc.lat, 45.68)
assert.strictEqual(M.parseSavedLocation('{"mode":"custom","name":"Bad"}'), null)
assert.deepStrictEqual(M.parseLocationQuery("46.27, -106.68"), { type: "coords", lat: 46.27, lon: -106.68, name: "46.27°N 106.68°W" })
assert.deepStrictEqual(M.parseLocationQuery("Bozeman, MT"), { type: "name", query: "Bozeman, MT" })
assert.strictEqual(M.parseLocationQuery("999, 10"), null)
assert.strictEqual(M.parseLocationQuery("   "), null)
assert.strictEqual(M.shouldUseImperial(geo.country), true)
assert.strictEqual(M.compassDirection(270), "W")
const w = M.parseOpenMeteo({
  current: { temperature_2m: 0, relative_humidity_2m: 150, wind_speed_10m: 16, wind_direction_10m: 90, precipitation: -2, weather_code: 3, is_day: 1 },
  daily: {
    time: ["2026-12-22", "2026-12-23", "2026-12-24", "2026-12-25"],
    weather_code: [0, 61, 71, 95],
    temperature_2m_max: [5, 2, -1, 0],
    temperature_2m_min: [-3, -4, -8, -5],
    precipitation_probability_max: [10, 80, 60, 90]
  }
}, "2026-12-22")
assert.strictEqual(w.humidity, 100)
assert.strictEqual(w.precipMm, 0)
assert.strictEqual(w.windDir, "E")
assert.strictEqual(w.daily.length, 3)
assert.strictEqual(w.daily[0].date, "2026-12-23")
assert.strictEqual(M.parseOpenMeteo({ current: { temperature_2m: 999 } }, ""), null)

// RADIO
const apps = M.parseMediaApps({
  items: [
    { name: "cliamp", desktopId: "cliamp", exec: "cliamp", kind: "tui", freq: "91.5" },
    { name: "Spotify", desktopId: "spotify", exec: "", kind: "gui", freq: "93.1" },
    { name: "Bad", desktopId: "bad;id", exec: "x", kind: "gui" },
    { name: "BadTui", desktopId: "badtui", exec: "cliamp; rm -rf", kind: "tui" },
    { name: "Apple Music", desktopId: "chrome-blgdilankhbcpipclgpdndahbehalgkh-Default", kind: "web", freq: "94.7" }
  ]
})
assert.strictEqual(apps.length, 3)
assert.strictEqual(apps[0].icon, "\u{F147D}")
assert.strictEqual(apps[1].icon, "\u{F04C7}")
assert.strictEqual(apps[2].icon, "\u{F0035}")

console.log("model.test.js: all assertions passed")
