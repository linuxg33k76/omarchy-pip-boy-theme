// Pure JS model & UI-safety helpers for io.github.linuxg33k76.pipboy-island.
// Kept Qt-free so Node unit tests can exercise every parser & sanitizer directly.

var TABS = ["stat", "data", "inv", "map", "radio"]

function clamp(value, min, max) {
  var n = Number(value)
  if (!isFinite(n)) return min
  if (n < min) return min
  if (n > max) return max
  return n
}

function stripControlChars(value) {
  return String(value === undefined || value === null ? "" : value)
    .replace(/[\u0000-\u001F\u007F]/g, " ")
}

// Safe string for Omarchy-owned sinks whose Text format we cannot control
// (bar.showTooltip, notifications). Strips control chars, collapses whitespace,
// bounds length, and escapes markup delimiters.
function sanitizeText(value, maxLen) {
  var limit = maxLen > 0 ? maxLen : 120
  var cleaned = stripControlChars(value).replace(/\s+/g, " ").trim()
  if (cleaned.length > limit) cleaned = cleaned.slice(0, Math.max(0, limit - 1)) + "…"
  return cleaned
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
}

// Safe string for our own PlainText component (textFormat: Text.PlainText).
function cleanPlainText(value, maxLen) {
  var limit = maxLen > 0 ? maxLen : 120
  var cleaned = stripControlChars(value).replace(/\s+/g, " ").trim()
  if (cleaned.length > limit) cleaned = cleaned.slice(0, Math.max(0, limit - 1)) + "…"
  return cleaned
}

function safeJsonParse(raw) {
  try {
    var text = String(raw || "")
    if (!text.trim()) return null
    return JSON.parse(text)
  } catch (e) {
    return null
  }
}

// ---------------------------------------------------------------------------
// Tabs
// ---------------------------------------------------------------------------

function normalizeTab(raw) {
  var t = String(raw || "").trim().toLowerCase()
  for (var i = 0; i < TABS.length; i++) {
    if (TABS[i] === t) return t
  }
  return "stat"
}

function stepTab(current, delta) {
  var idx = TABS.indexOf(normalizeTab(current))
  if (idx < 0) idx = 0
  var next = (idx + (delta || 1)) % TABS.length
  if (next < 0) next += TABS.length
  return TABS[next]
}

// ---------------------------------------------------------------------------
// STAT — Telemetry & Health Score
// ---------------------------------------------------------------------------

function parseTelemetry(raw) {
  var data = typeof raw === "string" ? safeJsonParse(raw) : raw
  if (!data || typeof data !== "object") return null

  var cpuPct = clamp(data.cpuPercent, 0, 100)
  var memTotal = Math.max(0, Number(data.memTotalBytes) || 0)
  var memUsed = clamp(data.memUsedBytes, 0, memTotal > 0 ? memTotal : Number.MAX_SAFE_INTEGER)
  var memPct = memTotal > 0 ? clamp((memUsed / memTotal) * 100, 0, 100) : clamp(data.memPercent, 0, 100)

  var diskTotal = Math.max(0, Number(data.diskTotalBytes) || 0)
  var diskUsed = clamp(data.diskUsedBytes, 0, diskTotal > 0 ? diskTotal : Number.MAX_SAFE_INTEGER)
  var diskPct = diskTotal > 0 ? clamp((diskUsed / diskTotal) * 100, 0, 100) : clamp(data.diskPercent, 0, 100)

  var hasBattery = data.hasBattery === true
  var batPct = hasBattery ? clamp(data.batteryPercent, 0, 100) : 100
  var batStatus = cleanPlainText(data.batteryStatus || (hasBattery ? "Unknown" : "AC"), 20)
  var batEta = (hasBattery && data.batteryEtaSeconds !== null && data.batteryEtaSeconds !== undefined &&
    isFinite(Number(data.batteryEtaSeconds)) && Number(data.batteryEtaSeconds) > 0)
    ? Math.round(clamp(data.batteryEtaSeconds, 1, 99 * 3600))
    : null

  var tempC = data.tempC !== null && data.tempC !== undefined && isFinite(Number(data.tempC))
    ? clamp(data.tempC, -20, 150)
    : null

  return {
    cpuPercent: cpuPct,
    cpuTotalTicks: Math.max(0, Number(data.cpuTotalTicks) || 0),
    cpuIdleTicks: Math.max(0, Number(data.cpuIdleTicks) || 0),
    cpuCores: Math.max(1, Math.floor(Number(data.cpuCores) || 1)),
    load1: Math.max(0, Number(data.load1) || 0),
    memTotalBytes: memTotal,
    memUsedBytes: memUsed,
    memPercent: memPct,
    diskTotalBytes: diskTotal,
    diskUsedBytes: diskUsed,
    diskPercent: diskPct,
    hasBattery: hasBattery,
    batteryPercent: batPct,
    batteryStatus: batStatus,
    batteryEtaSeconds: batEta,
    tempC: tempC,
    uptimeSeconds: Math.max(0, Number(data.uptimeSeconds) || 0),
    kernel: cleanPlainText(data.kernel || "", 40),
    arch: cleanPlainText(data.arch || "", 20),
    hostname: cleanPlainText(data.hostname || "", 40)
  }
}

function computeHealthScore(m) {
  if (!m) return 100
  var score = 100

  if (m.cpuPercent > 70) score -= (m.cpuPercent - 70) * 0.8
  if (m.memPercent > 75) score -= (m.memPercent - 75) * 0.9
  if (m.diskPercent > 80) score -= (m.diskPercent - 80) * 1.1

  if (m.hasBattery) {
    var status = String(m.batteryStatus || "").toLowerCase()
    if (status === "discharging" && m.batteryPercent < 25) {
      score -= (25 - m.batteryPercent) * 1.2
    }
  }

  if (m.tempC !== null && m.tempC > 80) {
    score -= (m.tempC - 80) * 1.5
  }

  return Math.round(clamp(score, 0, 100))
}

function healthTierFor(score) {
  var s = clamp(score, 0, 100)
  if (s >= 82) return "optimal"
  if (s >= 60) return "nominal"
  if (s >= 35) return "elevated"
  return "critical"
}

function metricSeverity(pct) {
  var p = clamp(pct, 0, 100)
  if (p >= 85) return "urgent"
  if (p >= 65) return "warning"
  return "accent"
}

function limbConditionFor(pct) {
  return Math.round(clamp(100 - clamp(pct, 0, 100), 0, 100))
}

function computeApScore(m) {
  if (!m) return 100
  if (m.hasBattery) return Math.round(clamp(m.batteryPercent, 0, 100))
  return Math.round(clamp(100 - m.memPercent, 0, 100))
}

function formatBytes(bytes, fmtNum) {
  var val = Math.max(0, Number(bytes) || 0)
  var units = ["B", "KB", "MB", "GB", "TB"]
  var idx = 0
  while (val >= 1024 && idx < units.length - 1) {
    val /= 1024
    idx++
  }
  var decimals = idx === 0 ? 0 : (val >= 100 ? 0 : 1)
  var num = fmtNum ? fmtNum(val, decimals) : val.toFixed(decimals)
  return num + " " + units[idx]
}

function formatUptime(seconds) {
  var s = Math.max(0, Math.floor(Number(seconds) || 0))
  var days = Math.floor(s / 86400)
  var hrs = Math.floor((s % 86400) / 3600)
  var mins = Math.floor((s % 3600) / 60)
  if (days > 0) return days + "d " + hrs + "h"
  if (hrs > 0) return hrs + "h " + mins + "m"
  return mins + "m"
}

function formatBatteryEta(seconds) {
  var s = Math.floor(Number(seconds) || 0)
  if (s <= 0) return ""
  if (s < 60) return "<1m"
  var hrs = Math.floor(s / 3600)
  var mins = Math.floor((s % 3600) / 60)
  if (hrs > 0) return hrs + "h " + mins + "m"
  return mins + "m"
}

// ---------------------------------------------------------------------------
// DATA — Calendar & Chrono
// ---------------------------------------------------------------------------

function dateKey(year, monthZeroBased, day) {
  var m = monthZeroBased + 1
  return year + "-" + (m < 10 ? "0" : "") + m + "-" + (day < 10 ? "0" : "") + day
}

function stepMonth(year, monthZeroBased, delta) {
  var total = year * 12 + monthZeroBased + (delta || 0)
  var nextYear = Math.floor(total / 12)
  var nextMonth = total % 12
  if (nextMonth < 0) {
    nextMonth += 12
    nextYear -= 1
  }
  return { year: nextYear, month: nextMonth }
}

function weekdayOrder(weekStart) {
  // weekStart: 0 = Sun, 1 = Mon (JS convention)
  var ws = ((Number(weekStart) || 0) % 7 + 7) % 7
  var out = []
  for (var i = 0; i < 7; i++) out.push((ws + i) % 7)
  return out
}

function isoWeek(dateObj) {
  var d = new Date(Date.UTC(dateObj.getFullYear(), dateObj.getMonth(), dateObj.getDate()))
  var dayNum = d.getUTCDay() || 7
  d.setUTCDate(d.getUTCDate() + 4 - dayNum)
  var yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1))
  return Math.ceil((((d - yearStart) / 86400000) + 1) / 7)
}

function dayOfYear(dateObj) {
  var start = new Date(Date.UTC(dateObj.getFullYear(), 0, 0))
  var cur = new Date(Date.UTC(dateObj.getFullYear(), dateObj.getMonth(), dateObj.getDate()))
  return Math.floor((cur - start) / 86400000)
}

function daysInYear(year) {
  return ((year % 4 === 0 && year % 100 !== 0) || year % 400 === 0) ? 366 : 365
}

function yearProgressPercent(dateObj) {
  var doy = dayOfYear(dateObj)
  var total = daysInYear(dateObj.getFullYear())
  return Math.round(clamp((doy / total) * 100, 0, 100))
}

function monthGrid(year, monthZeroBased, weekStart, todayKey) {
  var ws = ((Number(weekStart) || 0) % 7 + 7) % 7
  var first = new Date(year, monthZeroBased, 1)
  var offset = (first.getDay() - ws + 7) % 7
  var cursor = new Date(year, monthZeroBased, 1 - offset)
  var weeks = []

  for (var w = 0; w < 6; w++) {
    var cells = []
    var thursdayRef = new Date(cursor.getFullYear(), cursor.getMonth(), cursor.getDate() + 3)
    for (var d = 0; d < 7; d++) {
      var cy = cursor.getFullYear()
      var cm = cursor.getMonth()
      var cd = cursor.getDate()
      var key = dateKey(cy, cm, cd)
      cells.push({
        year: cy,
        month: cm,
        day: cd,
        key: key,
        inMonth: cm === monthZeroBased && cy === year,
        isToday: key === todayKey
      })
      cursor.setDate(cursor.getDate() + 1)
    }
    weeks.push({
      week: isoWeek(thursdayRef),
      days: cells
    })
  }
  return weeks
}

// ---------------------------------------------------------------------------
// INV — Recent Files
// ---------------------------------------------------------------------------

function fileIconFor(ext) {
  var e = String(ext || "").toLowerCase()
  if (/^(png|jpe?g|gif|webp|bmp|svg|ico|tiff?|avif|heic)$/.test(e)) return "\u{F02E9}"
  if (/^(py|js|ts|jsx|tsx|qml|c|cc|cpp|h|hpp|rs|go|sh|bash|zsh|lua|jsonc?|toml|ya?ml|xml|html|css|sql|rb|java|kt|zig)$/.test(e)) return "\u{F0169}"
  if (/^(zip|tar|gz|xz|bz2|zst|7z|rar|iso|dmg)$/.test(e)) return "\u{F02CA}"
  return "\u{F0219}"
}

function isSafeAbsolutePath(p) {
  if (typeof p !== "string") return false
  if (p.length === 0 || p.length > 512) return false
  if (p.charAt(0) !== "/") return false
  if (/[\u0000-\u001F\u007F]/.test(p)) return false
  return true
}

function parentDirOf(p) {
  if (!isSafeAbsolutePath(p)) return ""
  var idx = p.lastIndexOf("/")
  if (idx <= 0) return "/"
  return p.slice(0, idx)
}

function parseRecentFiles(raw) {
  var data = typeof raw === "string" ? safeJsonParse(raw) : raw
  var arr = Array.isArray(data) ? data : (data && Array.isArray(data.items) ? data.items : [])
  var out = []
  var seen = {}

  for (var i = 0; i < arr.length && out.length < 15; i++) {
    var item = arr[i]
    if (!item || typeof item !== "object") continue
    var path = String(item.path || "")
    if (!isSafeAbsolutePath(path)) continue
    if (seen[path]) continue
    seen[path] = true

    var rawName = String(item.name || path.slice(path.lastIndexOf("/") + 1))
    var name = cleanPlainText(rawName, 64)
    var dotIdx = name.lastIndexOf(".")
    var ext = dotIdx > 0 ? name.slice(dotIdx + 1).toLowerCase() : ""
    var sizeBytes = Math.max(0, Number(item.sizeBytes) || 0)
    var mtime = Math.max(0, Number(item.mtime) || 0)
    var dir = parentDirOf(path)

    out.push({
      path: path,
      dir: dir,
      name: name,
      ext: ext,
      icon: fileIconFor(ext),
      sizeBytes: sizeBytes,
      mtime: mtime,
      source: cleanPlainText(item.source || "fs", 12)
    })
  }
  return out
}

function totalSizeBytes(items) {
  if (!Array.isArray(items)) return 0
  var sum = 0
  for (var i = 0; i < items.length; i++) sum += Math.max(0, Number(items[i].sizeBytes) || 0)
  return sum
}

function formatRelativeAge(mtimeSeconds, nowSeconds) {
  var ts = Number(mtimeSeconds) || 0
  var now = Number(nowSeconds) || 0
  if (ts <= 0 || now <= 0) return ""
  var diff = Math.max(0, Math.floor(now - ts))
  if (diff < 60) return "NOW"
  if (diff < 3600) return Math.floor(diff / 60) + "m"
  if (diff < 86400) return Math.floor(diff / 3600) + "h"
  return Math.floor(diff / 86400) + "d"
}

// ---------------------------------------------------------------------------
// MAP — Weather & Geocoding
// ---------------------------------------------------------------------------

function parseLocationFile(raw) {
  var data = typeof raw === "string" ? safeJsonParse(raw) : raw
  if (!data || typeof data !== "object") return null

  var name = cleanPlainText(data.name || data.city || "", 64)
  var country = cleanPlainText(data.country_code || data.countryCode || data.country || "", 8).toUpperCase()
  var lat = data.latitude !== undefined ? data.latitude : data.lat
  var lon = data.longitude !== undefined ? data.longitude : data.lon
  var hasCoords = lat !== undefined && lon !== undefined && lat !== null && lon !== null &&
    isFinite(Number(lat)) && isFinite(Number(lon)) &&
    Number(lat) >= -90 && Number(lat) <= 90 &&
    Number(lon) >= -180 && Number(lon) <= 180

  if (!name && !hasCoords) return null
  return {
    name: name,
    country: country,
    hasCoords: hasCoords,
    lat: hasCoords ? Number(lat) : null,
    lon: hasCoords ? Number(lon) : null
  }
}

function parseSavedLocation(raw) {
  var data = typeof raw === "string" ? safeJsonParse(raw) : raw
  if (!data || typeof data !== "object") return null
  var mode = String(data.mode || "").trim().toLowerCase()
  if (mode === "auto") return { mode: "auto", loc: null }
  if (mode === "custom") {
    var loc = parseLocationFile(data)
    if (loc && loc.hasCoords) return { mode: "custom", loc: loc }
  }
  return null
}

// Accepts either a city/state query ("Denver, CO") or "lat, lon" coordinates.
function parseLocationQuery(raw) {
  var text = cleanPlainText(raw || "", 64)
  if (!text) return null
  var coordMatch = /^(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)$/.exec(text)
  if (coordMatch) {
    var lat = Number(coordMatch[1])
    var lon = Number(coordMatch[2])
    if (isFinite(lat) && isFinite(lon) && lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180) {
      return {
        type: "coords",
        lat: lat,
        lon: lon,
        name: formatCoords(lat, lon)
      }
    }
    return null
  }
  return { type: "name", query: text }
}

var US_STATES = {
  AL: "Alabama", AK: "Alaska", AZ: "Arizona", AR: "Arkansas", CA: "California",
  CO: "Colorado", CT: "Connecticut", DE: "Delaware", FL: "Florida", GA: "Georgia",
  HI: "Hawaii", ID: "Idaho", IL: "Illinois", IN: "Indiana", IA: "Iowa",
  KS: "Kansas", KY: "Kentucky", LA: "Louisiana", ME: "Maine", MD: "Maryland",
  MA: "Massachusetts", MI: "Michigan", MN: "Minnesota", MS: "Mississippi", MO: "Missouri",
  MT: "Montana", NE: "Nebraska", NV: "Nevada", NH: "New Hampshire", NJ: "New Jersey",
  NM: "New Mexico", NY: "New York", NC: "North Carolina", ND: "North Dakota", OH: "Ohio",
  OK: "Oklahoma", OR: "Oregon", PA: "Pennsylvania", RI: "Rhode Island", SC: "South Carolina",
  SD: "South Dakota", TN: "Tennessee", TX: "Texas", UT: "Utah", VT: "Vermont",
  VA: "Virginia", WA: "Washington", WV: "West Virginia", WI: "Wisconsin", WY: "Wyoming",
  DC: "District of Columbia"
}

function parseGeocodeResponse(raw, queryHint) {
  var data = typeof raw === "string" ? safeJsonParse(raw) : raw
  if (!data || !Array.isArray(data.results) || data.results.length === 0) return null

  var regionHint = ""
  if (queryHint && String(queryHint).indexOf(",") >= 0) {
    var parts = String(queryHint).split(",")
    regionHint = String(parts[1] || "").trim().toLowerCase()
    var fullState = US_STATES[regionHint.toUpperCase()]
    if (fullState) regionHint = fullState.toLowerCase()
  }

  var r = data.results[0]
  if (regionHint) {
    for (var i = 0; i < data.results.length; i++) {
      var cand = data.results[i]
      if (!cand || typeof cand !== "object") continue
      var admin = String(cand.admin1 || "").trim().toLowerCase()
      var country = String(cand.country_code || cand.country || "").trim().toLowerCase()
      if (admin === regionHint || country === regionHint || admin.indexOf(regionHint) === 0) {
        r = cand
        break
      }
    }
  }

  if (!r || typeof r !== "object") return null
  var lat = Number(r.latitude)
  var lon = Number(r.longitude)
  if (!isFinite(lat) || !isFinite(lon) || lat < -90 || lat > 90 || lon < -180 || lon > 180) return null
  var label = cleanPlainText(r.name || "", 64)
  if (regionHint && r.admin1) {
    var rawHint = String(queryHint).split(",")[1].trim()
    if (rawHint.length === 2) label = cleanPlainText(label + ", " + rawHint.toUpperCase(), 64)
  }
  return {
    name: label,
    country: cleanPlainText(r.country_code || "", 8).toUpperCase(),
    hasCoords: true,
    lat: lat,
    lon: lon
  }
}

function weatherConditionKey(code) {
  var c = Math.floor(Number(code))
  if (c === 0) return "map.cond.clear"
  if (c === 1 || c === 2) return "map.cond.partly"
  if (c === 3) return "map.cond.cloudy"
  if (c === 45 || c === 48) return "map.cond.fog"
  if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82)) return "map.cond.rain"
  if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "map.cond.snow"
  if (c >= 95 && c <= 99) return "map.cond.storm"
  return "map.cond.unknown"
}

function weatherIcon(code, isDay) {
  var c = Math.floor(Number(code))
  if (c === 0) return isDay === false ? "\u{F0594}" : "\u{F0599}"
  if (c === 1 || c === 2 || c === 3) return "\u{F0590}"
  if (c === 45 || c === 48) return "\u{F0591}"
  if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82)) return "\u{F0597}"
  if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "\u{F0598}"
  if (c >= 95 && c <= 99) return "\u{F0593}"
  return "\u{F0590}"
}

function compassDirection(degrees) {
  var dirs = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
  var d = Number(degrees)
  if (!isFinite(d)) return "N"
  var idx = Math.round((((d % 360) + 360) % 360) / 45) % 8
  return dirs[idx]
}

function formatCoords(lat, lon) {
  if (!isFinite(Number(lat)) || !isFinite(Number(lon))) return "--.-°, --.-°"
  var la = Number(lat)
  var lo = Number(lon)
  var laDir = la >= 0 ? "N" : "S"
  var loDir = lo >= 0 ? "E" : "W"
  return Math.abs(la).toFixed(2) + "°" + laDir + " " + Math.abs(lo).toFixed(2) + "°" + loDir
}

function shouldUseImperial(countryCode) {
  var c = String(countryCode || "").trim().toUpperCase()
  return c === "US" || c === "LR" || c === "MM" || c === "UNITED STATES"
}

function cToF(c) {
  return (Number(c) * 9) / 5 + 32
}

function kmhToMph(kmh) {
  return Number(kmh) * 0.621371
}

function parseOpenMeteo(raw, todayKey) {
  var data = typeof raw === "string" ? safeJsonParse(raw) : raw
  if (!data || typeof data !== "object" || !data.current || typeof data.current !== "object") return null

  var cur = data.current
  var tempC = Number(cur.temperature_2m)
  if (!isFinite(tempC) || tempC < -100 || tempC > 80) return null

  var humidity = clamp(cur.relative_humidity_2m, 0, 100)
  var windKmh = clamp(cur.wind_speed_10m, 0, 400)
  var windDeg = ((Number(cur.wind_direction_10m) || 0) % 360 + 360) % 360
  var precipMm = clamp(cur.precipitation, 0, 500)
  var code = Math.floor(Number(cur.weather_code) || 0)
  var isDay = cur.is_day === undefined ? true : Number(cur.is_day) !== 0

  var daily = []
  if (data.daily && Array.isArray(data.daily.time)) {
    var times = data.daily.time
    var codes = Array.isArray(data.daily.weather_code) ? data.daily.weather_code : []
    var highs = Array.isArray(data.daily.temperature_2m_max) ? data.daily.temperature_2m_max : []
    var lows = Array.isArray(data.daily.temperature_2m_min) ? data.daily.temperature_2m_min : []
    var pops = Array.isArray(data.daily.precipitation_probability_max) ? data.daily.precipitation_probability_max : []

    for (var i = 0; i < times.length && daily.length < 3; i++) {
      var dt = String(times[i] || "")
      if (todayKey && dt === todayKey && times.length > 3) continue
      var hi = Number(highs[i])
      var lo = Number(lows[i])
      if (!isFinite(hi) || !isFinite(lo)) continue
      daily.push({
        date: cleanPlainText(dt, 16),
        code: Math.floor(Number(codes[i]) || 0),
        icon: weatherIcon(codes[i], true),
        highC: clamp(hi, -100, 80),
        lowC: clamp(lo, -100, 80),
        precipProb: clamp(pops[i], 0, 100)
      })
    }
  }

  return {
    tempC: tempC,
    humidity: Math.round(humidity),
    windKmh: windKmh,
    windDeg: windDeg,
    windDir: compassDirection(windDeg),
    precipMm: precipMm,
    code: code,
    conditionKey: weatherConditionKey(code),
    icon: weatherIcon(code, isDay),
    isDay: isDay,
    daily: daily
  }
}

// ---------------------------------------------------------------------------
// RADIO — Installed Media Apps
// ---------------------------------------------------------------------------

function mediaIconFor(name, desktopId) {
  var hay = (String(name || "") + " " + String(desktopId || "")).toLowerCase()
  if (hay.indexOf("spotify") >= 0) return "\u{F04C7}"
  if (hay.indexOf("apple music") >= 0 || hay.indexOf("applemusic") >= 0 || hay.indexOf("blgdilankhbcpipclgpdndahbehalgkh") >= 0) return "\u{F0035}"
  if (hay.indexOf("cliamp") >= 0) return "\u{F147D}"
  if (hay.indexOf("youtube") >= 0) return "\u{F05C3}"
  if (hay.indexOf("flowtunes") >= 0) return "\u{F0439}"
  if (hay.indexOf("mpv") >= 0 || hay.indexOf("vlc") >= 0 || hay.indexOf("omaview") >= 0 || hay.indexOf("viewer") >= 0 || hay.indexOf("video") >= 0) return "\u{F0230}"
  return "\u{F075A}"
}

function isSafeDesktopId(value) {
  if (typeof value !== "string") return false
  return /^[A-Za-z0-9._-]{1,128}$/.test(value)
}

function isSafeCommandName(value) {
  if (typeof value !== "string") return false
  return /^[A-Za-z0-9._+/-]{1,128}$/.test(value) && !/[\u0000-\u001F\u007F]/.test(value)
}

function parseMediaApps(raw) {
  var data = typeof raw === "string" ? safeJsonParse(raw) : raw
  var arr = Array.isArray(data) ? data : (data && Array.isArray(data.items) ? data.items : [])
  var out = []
  var seen = {}

  for (var i = 0; i < arr.length && out.length < 12; i++) {
    var item = arr[i]
    if (!item || typeof item !== "object") continue
    var desktopId = String(item.desktopId || "")
    if (!isSafeDesktopId(desktopId) || seen[desktopId]) continue
    seen[desktopId] = true

    var kind = String(item.kind || "gui").toLowerCase()
    if (kind !== "tui" && kind !== "web" && kind !== "gui") kind = "gui"
    var execCmd = String(item.exec || "")
    if (kind === "tui" && !isSafeCommandName(execCmd)) continue

    var name = cleanPlainText(item.name || desktopId, 48)
    out.push({
      name: name,
      desktopId: desktopId,
      exec: kind === "tui" ? execCmd : "",
      kind: kind,
      subtitle: cleanPlainText(item.subtitle || "", 60),
      freq: cleanPlainText(item.freq || "98.3", 8),
      icon: mediaIconFor(name, desktopId)
    })
  }
  return out
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    TABS: TABS,
    clamp: clamp,
    sanitizeText: sanitizeText,
    cleanPlainText: cleanPlainText,
    normalizeTab: normalizeTab,
    stepTab: stepTab,
    parseTelemetry: parseTelemetry,
    computeHealthScore: computeHealthScore,
    healthTierFor: healthTierFor,
    metricSeverity: metricSeverity,
    limbConditionFor: limbConditionFor,
    computeApScore: computeApScore,
    formatBytes: formatBytes,
    formatUptime: formatUptime,
    formatBatteryEta: formatBatteryEta,
    dateKey: dateKey,
    stepMonth: stepMonth,
    weekdayOrder: weekdayOrder,
    isoWeek: isoWeek,
    dayOfYear: dayOfYear,
    daysInYear: daysInYear,
    yearProgressPercent: yearProgressPercent,
    monthGrid: monthGrid,
    fileIconFor: fileIconFor,
    isSafeAbsolutePath: isSafeAbsolutePath,
    parentDirOf: parentDirOf,
    parseRecentFiles: parseRecentFiles,
    totalSizeBytes: totalSizeBytes,
    formatRelativeAge: formatRelativeAge,
    parseLocationFile: parseLocationFile,
    parseSavedLocation: parseSavedLocation,
    parseLocationQuery: parseLocationQuery,
    parseGeocodeResponse: parseGeocodeResponse,
    weatherConditionKey: weatherConditionKey,
    weatherIcon: weatherIcon,
    compassDirection: compassDirection,
    formatCoords: formatCoords,
    shouldUseImperial: shouldUseImperial,
    cToF: cToF,
    kmhToMph: kmhToMph,
    parseOpenMeteo: parseOpenMeteo,
    mediaIconFor: mediaIconFor,
    isSafeDesktopId: isSafeDesktopId,
    isSafeCommandName: isSafeCommandName,
    parseMediaApps: parseMediaApps
  }
}
