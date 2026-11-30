import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons as Commons
import "Schedule.js" as Schedule

// Look Away scheduler, modelled on Stretchly. Owns all state: settings
// (normalized from the bar entry in shell.json), the break schedule, pause,
// natural breaks, Do Not Disturb hold, and daily stats. The bar widget and
// its panel only display this and call its methods.
//
// Timekeeping is wall-clock based: a suspend shows up as a gap between ticks
// and is treated like idle time.
Scope {
  id: root

  // Injected by omarchy-shell.
  property var shell: null
  property var manifest: null
  readonly property string pluginId: "io.github.manofcolombia.look-away"

  readonly property string home: Quickshell.env("HOME")
  readonly property string stateDir: home + "/.local/state/" + pluginId
  readonly property string dndPath: home + "/.local/state/omarchy/notifications/quiet.json"
  readonly property string chimePath: "/usr/share/sounds/freedesktop/stereo/complete.oga"

  property var cfg: Schedule.normalize({})
  property var store: ({ pausedUntil: 0, days: {} })
  property bool dataReady: false
  property bool dnd: false
  property bool fortuneAvailable: false

  // Schedule.
  property int minisSinceLong: 0
  property real slotStartedAt: Date.now()
  property real nextBreakAt: Date.now() + Schedule.slotMs(cfg)
  property int postponesUsed: 0
  property real idleStartedAt: 0

  // Current break.
  property bool breakActive: false
  property string breakKind: "mini"
  property real breakStartedAt: 0
  property real breakEndsAt: 0
  property string ideaKey: ""
  property string fortuneText: ""

  property real now: Date.now()
  property real lastTickAt: Date.now()

  readonly property string upcomingKind: Schedule.nextKind(cfg, minisSinceLong)
  readonly property bool paused: store.pausedUntil !== 0
  readonly property bool idleNow: cfg.naturalBreaks && idle.isIdle
  // Why the countdown is held, or "" while it runs.
  readonly property string holdReason: paused ? "paused"
    : upcomingKind === "" ? "off"
    : idleNow ? "idle"
    : (cfg.respectDnd && dnd) ? "dnd" : ""
  readonly property int secondsUntilBreak: Math.max(0, Math.ceil((nextBreakAt - now) / 1000))
  readonly property real slotProgress: {
    var span = nextBreakAt - slotStartedAt
    return span > 0 ? Math.max(0, Math.min(1, (now - slotStartedAt) / span)) : 0
  }
  readonly property int warnSeconds: Schedule.notifySec(cfg, upcomingKind)
  readonly property bool warning: !breakActive && holdReason === "" && warnSeconds > 0
    && secondsUntilBreak <= warnSeconds
  readonly property int breakTotalSeconds: Schedule.durationSec(cfg, breakKind)
  readonly property int breakSecondsLeft: Math.max(0, Math.ceil((breakEndsAt - now) / 1000))
  readonly property bool canPostpone: Schedule.canPostpone(cfg, postponesUsed)
  readonly property string todayKey: Schedule.dayKey(now)
  readonly property var today: Schedule.day(store, now)

  // ------------------------------------------------------------ settings

  // The widget's shell.json entry exactly as written, so saving a panel
  // change can leave everything else in it alone.
  property var entry: ({})

  function configure(raw) {
    entry = raw && typeof raw === "object" ? raw : {}
    var oldSlot = Schedule.slotMs(cfg)
    var wasOff = upcomingKind === ""
    cfg = Schedule.normalize(raw)
    if (breakActive) return
    if (wasOff && upcomingKind !== "") { schedule(); return }
    var slot = Schedule.slotMs(cfg)
    if (slot !== oldSlot && postponesUsed === 0) {
      // Keep the time already worked; never land inside the warning window.
      var earliest = Date.now() + (Schedule.notifySec(cfg, upcomingKind) + 5) * 1000
      nextBreakAt = Math.max(earliest, slotStartedAt + slot)
    }
  }

  // Settings are written to shell.json only from an explicit panel action,
  // and only the key the user changed; defaults are left out of the file.
  function setSetting(key, value) {
    save(Schedule.withSetting(entry, key, value))
  }

  function restoreDefaults() {
    save(Schedule.withoutSettings(entry))
  }

  function save(next) {
    configure(next)
    if (shell && typeof shell.updateEntryInline === "function")
      shell.updateEntryInline(pluginId, next)
  }

  // ------------------------------------------------------------ schedule

  function schedule() {
    var t = Date.now()
    slotStartedAt = t
    nextBreakAt = t + Schedule.slotMs(cfg)
    postponesUsed = 0
  }

  function advance(kind) {
    if (kind === "long") minisSinceLong = 0
    else minisSinceLong += 1
    schedule()
  }

  function startBreak(kind) {
    if (breakActive || paused) return
    kind = kind || upcomingKind
    if (kind !== "mini" && kind !== "long") return
    var t = Date.now()
    breakKind = kind
    breakStartedAt = t
    breakEndsAt = t + Schedule.durationSec(cfg, kind) * 1000
    pickIdea(kind)
    now = t
    breakActive = true
  }

  // outcome: "done" (ran to the end) or "skipped".
  function finishBreak(outcome) {
    if (!breakActive) return
    var t = Date.now()
    breakActive = false
    var rested = Math.round((Math.min(t, breakEndsAt) - breakStartedAt) / 1000)
    var next = Schedule.record(store, t, outcome === "done" ? breakKind : "skipped")
    store = Schedule.record(next, t, "restSec", Math.max(0, rested))
    saveSoon()
    if (outcome === "done" && cfg.sounds && !chime.running) chime.running = true
    advance(breakKind)
  }

  function postpone() {
    if (!canPostpone) return
    var kind = breakActive ? breakKind : upcomingKind
    if (!kind) return
    breakActive = false
    postponesUsed += 1
    store = Schedule.record(store, Date.now(), "postponed")
    saveSoon()
    nextBreakAt = Date.now() + Schedule.postponeMs(cfg, kind)
  }

  // Panel: skip the upcoming break without taking it.
  function skipNext() {
    if (breakActive || !upcomingKind) return
    store = Schedule.record(store, Date.now(), "skipped")
    saveSoon()
    advance(upcomingKind)
  }

  function resetBreaks() {
    if (breakActive) return
    minisSinceLong = 0
    schedule()
  }

  // minutes > 0 pauses for that long; "morning" until cfg.morningHour; -1 indefinitely.
  function pause(minutes) {
    if (breakActive) finishBreak("skipped")
    var until = minutes === "morning" ? Schedule.nextMorningMs(Date.now(), cfg.morningHour)
      : minutes === -1 ? -1 : Date.now() + Number(minutes) * 60000
    store = { pausedUntil: until, days: store.days }
    saveSoon()
  }

  function resume() {
    if (!paused) return
    store = { pausedUntil: 0, days: store.days }
    saveSoon()
    minisSinceLong = 0
    schedule()
  }

  function togglePause() { paused ? resume() : pause(-1) }

  // Time away counts as a long break: start the cycle over.
  function naturalBreak(seconds) {
    if (paused || breakActive || !cfg.naturalBreaks) return
    var t = Date.now()
    store = Schedule.record(Schedule.record(store, t, "natural"), t, "restSec", Math.round(seconds))
    saveSoon()
    minisSinceLong = 0
    schedule()
  }

  // ------------------------------------------------------------ ideas

  function pickIdea(kind) {
    fortuneText = ""
    if (!cfg.ideas) { ideaKey = ""; return }
    var count = kind === "long" ? 8 : 12
    ideaKey = (kind === "long" ? "longIdea." : "miniIdea.") + (1 + Math.floor(Math.random() * count))
    if (cfg.fortune && fortuneAvailable && !fortuneProc.running) fortuneProc.running = true
  }

  function refreshFortune() {
    if (!fortuneCheck.running) fortuneCheck.running = true
  }

  // `fortune` (fortune-mod) is optional. Fixed argv, no shell
  // interpolation; output is bounded and shown as plain text.
  Process {
    id: fortuneProc
    command: ["fortune", "-s"]
    stdout: StdioCollector {
      onStreamFinished: {
        var t = String(text || "").replace(/\s+$/, "")
        if (t.length > 0 && root.breakActive) root.fortuneText = t.slice(0, 400)
      }
    }
  }

  Process {
    id: fortuneCheck
    command: ["sh", "-c", "command -v fortune >/dev/null 2>&1"]
    onExited: function(code) { root.fortuneAvailable = code === 0 }
  }

  Process {
    id: chime
    command: ["pw-play", root.chimePath]
  }

  // ------------------------------------------------------------ persistence

  function saveSoon() { if (dataReady) saveTimer.restart() }

  Timer {
    id: saveTimer
    interval: 1500
    onTriggered: dataFile.setText(JSON.stringify(root.store) + "\n")
  }

  Process {
    id: prepare
    command: ["sh", "-c", "umask 077 && mkdir -p -- \"$1\" && { [ -e \"$1/data.json\" ] || : > \"$1/data.json\"; }",
      "look-away-state", root.stateDir]
    onExited: function(code) { if (code === 0) dataFile.path = root.stateDir + "/data.json" }
  }

  FileView {
    id: dataFile
    atomicWrites: true
    printErrors: false
    onLoaded: root.loadData(text())
    onLoadFailed: root.loadData("")
  }

  function loadData(text) {
    if (dataReady) return
    var read = Schedule.parseData(text)
    // Stats recorded before the file loaded are kept on top.
    for (var key in store.days) {
      var d = store.days[key]
      for (var field in d) if (d[field]) read = Schedule.record(read, new Date(key + "T12:00:00").getTime(), field, d[field])
    }
    if (read.pausedUntil > 0 && read.pausedUntil <= Date.now()) read.pausedUntil = 0
    store = read
    dataReady = true
  }

  // Omarchy's Do Not Disturb state, written by its notification service.
  FileView {
    path: root.dndPath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try { root.dnd = JSON.parse(text()).dnd === true } catch (e) { root.dnd = false }
    }
    onLoadFailed: root.dnd = false
  }

  // ------------------------------------------------------------ clock

  IdleMonitor {
    id: idle
    enabled: root.cfg.naturalBreaks && !root.paused
    timeout: root.cfg.naturalIdle * 60
    respectInhibitors: true
    onIsIdleChanged: {
      if (isIdle) root.idleStartedAt = Date.now() - root.cfg.naturalIdle * 60000
      else if (root.idleStartedAt > 0) {
        root.naturalBreak((Date.now() - root.idleStartedAt) / 1000)
        root.idleStartedAt = 0
      }
    }
  }

  Timer {
    interval: 1000
    running: true
    repeat: true
    onTriggered: {
      var t = Date.now()
      var delta = t - root.lastTickAt
      root.lastTickAt = t
      root.now = t

      // A long gap means the machine was suspended.
      if (delta > 30000 && !idle.isIdle && delta >= root.cfg.naturalIdle * 60000) {
        root.naturalBreak(delta / 1000)
        return
      }

      if (root.paused && root.store.pausedUntil > 0 && t >= root.store.pausedUntil) {
        root.resume()
        return
      }

      if (root.breakActive) {
        if (t >= root.breakEndsAt) root.finishBreak("done")
      } else if (root.holdReason !== "") {
        // Hold the countdown where it is.
        root.slotStartedAt += delta
        root.nextBreakAt += delta
      } else if (t >= root.nextBreakAt) {
        root.startBreak()
      }
    }
  }

  Component.onCompleted: {
    prepare.running = true
    refreshFortune()
  }

  // ------------------------------------------------------------ windows

  Commons.Translations { id: tr; directory: Qt.resolvedUrl("i18n") }

  Variants {
    model: root.breakActive ? Quickshell.screens : []
    BreakScreen { service: root; strings: tr }
  }

  Variants {
    model: root.warning ? Quickshell.screens : []
    BreakToast { service: root; strings: tr }
  }
}
