.pragma library

// Pure scheduling, settings, and stats logic for Look Away. No QML types, so
// it can be exercised directly with node (see tests/schedule.test.js).

// Defaults follow Stretchly: a 20 s mini break every 10 min, and every third
// break (after 2 minis) a 5 min long break. Mini breaks warn 10 s ahead, long
// breaks 30 s ahead; each can be postponed once (2 / 5 min).
var DEFAULTS = {
  miniEnabled: true,
  miniInterval: 10,        // minutes between breaks
  miniDuration: 20,        // seconds
  miniNotify: 10,          // seconds of warning, 0 = none
  miniPostpone: 2,         // minutes
  longEnabled: true,
  longAfter: 2,            // mini breaks before each long break
  longDuration: 5,         // minutes
  longNotify: 30,          // seconds of warning, 0 = none
  longPostpone: 5,         // minutes
  postponeLimit: 1,        // postpones per break, 0 = none
  strict: false,           // no skip, no postpone
  naturalBreaks: true,     // idle this long counts as a long break
  naturalIdle: 5,          // minutes
  respectDnd: true,        // hold breaks while Do Not Disturb is on
  ideas: true,             // show a break idea
  fortune: true,           // use `fortune` for ideas when installed
  sounds: true,            // chime when a break ends
  morningHour: 7,          // "pause until morning" resumes at this hour
  showCountdown: true      // minutes label beside the bar icon
}

// [min, max] for every numeric setting.
var LIMITS = {
  miniInterval: [1, 240],
  miniDuration: [5, 600],
  miniNotify: [0, 120],
  miniPostpone: [1, 60],
  longAfter: [0, 20],
  longDuration: [1, 60],
  longNotify: [0, 300],
  longPostpone: [1, 60],
  postponeLimit: [0, 10],
  naturalIdle: [1, 120],
  morningHour: [0, 23]
}

var PAUSE_OPTIONS = [30, 60, 120, 300]   // minutes, plus "morning" and "forever"

function normalize(raw) {
  var s = raw && typeof raw === "object" ? raw : {}
  var out = {}
  for (var key in DEFAULTS) {
    var def = DEFAULTS[key]
    var v = s[key]
    if (typeof def === "boolean") {
      out[key] = typeof v === "boolean" ? v : def
    } else {
      var n = Math.round(Number(v))
      var lim = LIMITS[key]
      out[key] = (v !== null && v !== undefined && v !== "" && isFinite(n) && n >= lim[0] && n <= lim[1]) ? n : def
    }
  }
  return out
}

// The user's shell.json entry with one setting changed and nothing else
// touched: other keys, including ones this plugin doesn't know, keep their
// exact values. A value equal to its default is removed rather than written.
function withSetting(entry, key, value) {
  var out = {}
  for (var k in (entry || {})) if (k !== "id") out[k] = entry[k]
  if (value === DEFAULTS[key]) delete out[key]
  else out[key] = value
  return out
}

// The entry with only this plugin's own settings removed (Restore defaults).
function withoutSettings(entry) {
  var out = {}
  for (var k in (entry || {})) if (k !== "id" && !(k in DEFAULTS)) out[k] = entry[k]
  return out
}

// Which break the next slot holds: "mini", "long", or "" when both are off.
function nextKind(cfg, minisSinceLong) {
  if (!cfg.miniEnabled && !cfg.longEnabled) return ""
  if (!cfg.longEnabled) return "mini"
  if (!cfg.miniEnabled || minisSinceLong >= cfg.longAfter) return "long"
  return "mini"
}

// Time from the end of one break to the next. With mini breaks off, long
// breaks keep their place in the schedule (every longAfter + 1 slots).
function slotMs(cfg) {
  var slots = !cfg.miniEnabled && cfg.longEnabled ? cfg.longAfter + 1 : 1
  return cfg.miniInterval * slots * 60000
}

function durationSec(cfg, kind) {
  return kind === "long" ? cfg.longDuration * 60 : cfg.miniDuration
}

function notifySec(cfg, kind) {
  return kind === "long" ? cfg.longNotify : cfg.miniNotify
}

function postponeMs(cfg, kind) {
  return (kind === "long" ? cfg.longPostpone : cfg.miniPostpone) * 60000
}

function canPostpone(cfg, postponesUsed) {
  return !cfg.strict && postponesUsed < cfg.postponeLimit
}

// Next local occurrence of hour:00 strictly after nowMs.
function nextMorningMs(nowMs, hour) {
  var d = new Date(nowMs)
  d.setHours(hour, 0, 0, 0)
  if (d.getTime() <= nowMs) d.setDate(d.getDate() + 1)
  return d.getTime()
}

function pad2(n) { return (n < 10 ? "0" : "") + n }

// 0:07, 4:59, 1:02:03
function clock(sec) {
  sec = Math.max(0, Math.ceil(sec))
  var h = Math.floor(sec / 3600), m = Math.floor(sec % 3600 / 60), s = sec % 60
  return h > 0 ? h + ":" + pad2(m) + ":" + pad2(s) : m + ":" + pad2(s)
}

// Compact bar label, at most 3 glyphs: 45s, 9m, 59m, 2h.
function barLabel(sec) {
  sec = Math.max(0, Math.ceil(sec))
  if (sec < 60) return sec + "s"
  var m = Math.ceil(sec / 60)
  return m < 100 ? m + "m" : Math.round(m / 60) + "h"
}

function dayKey(ms) {
  var d = new Date(ms)
  return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate())
}

var STAT_FIELDS = ["mini", "long", "skipped", "postponed", "natural", "restSec"]
var KEEP_DAYS = 30

function emptyDay() {
  var d = {}
  for (var i = 0; i < STAT_FIELDS.length; i++) d[STAT_FIELDS[i]] = 0
  return d
}

// Parse the persisted state file defensively; anything malformed is dropped.
function parseData(text) {
  var out = { pausedUntil: 0, days: {} }
  var raw = String(text || "")
  if (!raw.trim() || raw.length > 262144) return out
  var read
  try { read = JSON.parse(raw) } catch (e) { return out }
  if (!read || typeof read !== "object") return out
  var p = Number(read.pausedUntil)
  if (isFinite(p) && (p === -1 || p >= 0)) out.pausedUntil = p
  var days = read.days && typeof read.days === "object" ? read.days : {}
  for (var key in days) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(key)) continue
    var day = emptyDay()
    for (var i = 0; i < STAT_FIELDS.length; i++) {
      var n = Math.round(Number(days[key][STAT_FIELDS[i]]))
      day[STAT_FIELDS[i]] = isFinite(n) && n >= 0 && n < 1e7 ? n : 0
    }
    out.days[key] = day
  }
  return out
}

// Returns a new data object with `amount` added to `field` for the day of
// nowMs, keeping only the most recent KEEP_DAYS days.
function record(data, nowMs, field, amount) {
  var key = dayKey(nowMs)
  var days = {}
  var keys = Object.keys(data.days || {})
  if (keys.indexOf(key) === -1) keys.push(key)
  keys = keys.sort().slice(-KEEP_DAYS)
  // A day older than everything kept has nothing to add to.
  if (keys.indexOf(key) === -1) return data
  for (var i = 0; i < keys.length; i++) {
    var src = (data.days || {})[keys[i]] || emptyDay()
    var copy = {}
    for (var j = 0; j < STAT_FIELDS.length; j++) copy[STAT_FIELDS[j]] = src[STAT_FIELDS[j]] || 0
    days[keys[i]] = copy
  }
  days[key][field] = (days[key][field] || 0) + (amount === undefined ? 1 : amount)
  return { pausedUntil: data.pausedUntil || 0, days: days }
}

function day(data, ms) {
  return (data.days || {})[dayKey(ms)] || emptyDay()
}

// The last n days, oldest first, each { key, ms, taken, skipped, ... }.
function lastDays(data, nowMs, n) {
  var out = []
  for (var i = n - 1; i >= 0; i--) {
    var d = new Date(nowMs)
    d.setHours(12, 0, 0, 0)
    d.setDate(d.getDate() - i)
    var row = day(data, d.getTime())
    out.push({
      key: dayKey(d.getTime()), ms: d.getTime(),
      taken: row.mini + row.long, skipped: row.skipped, postponed: row.postponed,
      natural: row.natural, restSec: row.restSec
    })
  }
  return out
}

// Share of scheduled breaks actually taken (0..1), or -1 with none due.
function compliance(row) {
  var taken = (row.mini || 0) + (row.long || 0)
  var due = taken + (row.skipped || 0)
  return due > 0 ? taken / due : -1
}

// Consecutive days, ending today or yesterday, with breaks taken and none skipped.
function streak(data, nowMs) {
  var count = 0
  for (var i = 0; i < KEEP_DAYS; i++) {
    var d = new Date(nowMs)
    d.setHours(12, 0, 0, 0)
    d.setDate(d.getDate() - i)
    var row = day(data, d.getTime())
    var taken = row.mini + row.long
    if (taken > 0 && row.skipped === 0) count++
    else if (i === 0) continue   // today may still be in progress
    else break
  }
  return count
}
