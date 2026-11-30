// node tests/schedule.test.js — loads Schedule.js (a QML JS library) in a sandbox.
const fs = require("fs"), path = require("path"), vm = require("vm"), assert = require("assert")
const src = fs.readFileSync(path.join(__dirname, "..", "Schedule.js"), "utf8").replace(".pragma library", "")
const S = {}; vm.runInNewContext(src + "\nObject.assign(S, {DEFAULTS, normalize, withSetting, withoutSettings, nextKind, slotMs, durationSec, notifySec, postponeMs, canPostpone, nextMorningMs, clock, barLabel, dayKey, parseData, record, lastDays, compliance, streak})", { S })

const d = S.normalize({})
assert.deepStrictEqual(JSON.parse(JSON.stringify(d)), JSON.parse(JSON.stringify(S.DEFAULTS)))
// Clamping and type checks
const n = S.normalize({ miniInterval: 0, miniDuration: "30", strict: "yes", longAfter: 999, naturalIdle: null })
assert.strictEqual(n.miniInterval, 10); assert.strictEqual(n.miniDuration, 30)
assert.strictEqual(n.strict, false); assert.strictEqual(n.longAfter, 2); assert.strictEqual(n.naturalIdle, 5)
// Saving a panel change touches only that key (checklist: no overwriting user config)
const plain = (o) => JSON.parse(JSON.stringify(o))
const entry = { id: "x", miniInterval: 0, note: "mine", strict: "yes" }
assert.deepStrictEqual(plain(S.withSetting(entry, "sounds", false)), { miniInterval: 0, note: "mine", strict: "yes", sounds: false })
assert.deepStrictEqual(plain(S.withSetting({ miniInterval: 20 }, "miniInterval", 10)), {})   // back to default: removed
assert.deepStrictEqual(plain(S.withSetting(undefined, "longAfter", 6)), { longAfter: 6 })
assert.deepStrictEqual(plain(S.withoutSettings(entry)), { note: "mine" })            // restore defaults keeps foreign keys
assert.strictEqual(entry.note, "mine"); assert.strictEqual(entry.sounds, undefined)   // input not mutated

// Stretchly cadence: mini, mini, long
assert.strictEqual(S.nextKind(d, 0), "mini"); assert.strictEqual(S.nextKind(d, 1), "mini"); assert.strictEqual(S.nextKind(d, 2), "long")
assert.strictEqual(S.nextKind(S.normalize({ longAfter: 0 }), 0), "long")
assert.strictEqual(S.nextKind(S.normalize({ longEnabled: false }), 5), "mini")
assert.strictEqual(S.nextKind(S.normalize({ miniEnabled: false, longEnabled: false }), 0), "")
assert.strictEqual(S.slotMs(d), 600000)
assert.strictEqual(S.slotMs(S.normalize({ miniEnabled: false })), 1800000)  // long every 30 min
assert.strictEqual(S.durationSec(d, "long"), 300); assert.strictEqual(S.durationSec(d, "mini"), 20)
assert.strictEqual(S.notifySec(d, "long"), 30); assert.strictEqual(S.postponeMs(d, "mini"), 120000)
assert.ok(S.canPostpone(d, 0)); assert.ok(!S.canPostpone(d, 1)); assert.ok(!S.canPostpone(S.normalize({ strict: true }), 0))

// Morning: before 7 → today 7:00; after → tomorrow
const t = new Date(2026, 10, 30, 5, 0).getTime()
assert.strictEqual(new Date(S.nextMorningMs(t, 7)).getDate(), 30)
assert.strictEqual(new Date(S.nextMorningMs(new Date(2026, 10, 30, 9).getTime(), 7)).getDate(), 1)

assert.strictEqual(S.clock(7), "0:07"); assert.strictEqual(S.clock(3723), "1:02:03")
assert.strictEqual(S.barLabel(45), "45s"); assert.strictEqual(S.barLabel(61), "2m"); assert.strictEqual(S.barLabel(600), "10m")
assert.strictEqual(S.barLabel(240 * 60), "4h")
for (let s = 0; s < 240 * 60; s += 7) assert.ok(S.barLabel(s).length <= 3, "label too wide at " + s)

// Persistence: malformed input is dropped, not trusted
assert.strictEqual(S.parseData("not json").pausedUntil, 0)
const bad = S.parseData(JSON.stringify({ pausedUntil: -5, days: { "x": {}, "2026-11-30": { mini: -1, long: "2", skipped: 1e9 } } }))
assert.strictEqual(bad.pausedUntil, 0); assert.deepStrictEqual(Object.keys(bad.days), ["2026-11-30"])
assert.strictEqual(bad.days["2026-11-30"].mini, 0); assert.strictEqual(bad.days["2026-11-30"].long, 2); assert.strictEqual(bad.days["2026-11-30"].skipped, 0)
assert.strictEqual(S.parseData(JSON.stringify({ pausedUntil: -1 })).pausedUntil, -1)

// Stats: record, prune to 30 days, summaries
let data = { pausedUntil: 0, days: {} }
const now = new Date(2026, 10, 30, 12).getTime()
for (let i = 0; i < 40; i++) data = S.record(data, now - i * 86400000, "mini")
assert.strictEqual(Object.keys(data.days).length, 30)
data = S.record(data, now, "skipped"); data = S.record(data, now, "restSec", 20)
const week = S.lastDays(data, now, 7)
assert.strictEqual(week.length, 7); assert.strictEqual(week[6].key, "2026-11-30"); assert.strictEqual(week[6].skipped, 1)
assert.strictEqual(S.compliance(data.days["2026-11-30"]), 0.5); assert.strictEqual(S.compliance({}), -1)
assert.strictEqual(S.streak(data, now), 29)   // today has a skip but is in progress; 29 clean days before it
console.log("schedule tests passed")
