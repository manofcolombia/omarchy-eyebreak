import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Schedule.js" as Schedule

// Bar icon + countdown for Look Away, with a panel for status, settings, and
// stats. Left: panel · right: pause/resume · middle: break now.
Panel {
  id: root
  moduleName: "io.github.manofcolombia.look-away"

  readonly property var service: bar && bar.shell ? bar.shell.serviceFor(moduleName) : null
  readonly property bool paused: !!service && service.paused
  readonly property bool held: !!service && service.holdReason !== ""
  readonly property int secondsLeft: service ? service.secondsUntilBreak : 0
  readonly property bool showLabel: !!service && service.cfg.showCountdown && !held && !vertical
  readonly property bool vertical: bar ? bar.vertical : false
  property string tab: "status"

  // Settings live on this widget's shell.json entry; the service owns them.
  function pushSettings() { if (service) service.configure(settings) }
  onSettingsChanged: pushSettings()
  onServiceChanged: pushSettings()
  onOpenedChanged: if (opened && service) service.refreshFortune()

  Commons.Translations { id: tr; directory: Qt.resolvedUrl("i18n") }

  // The slot is sized for the widest label it can show ("88m"; labels are at
  // most three glyphs), so the widget neither overflows into its neighbours
  // nor shifts them as the countdown ticks.
  TextMetrics {
    id: labelMetrics
    font.family: root.bar ? root.bar.fontFamily : Style.font.family
    font.pixelSize: Style.bar.iconFont
    text: "88m"
  }

  visible: !!service
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.paused ? "󰈉" : (root.service && root.service.upcomingKind === "long" ? "󰖃" : "󰈈")
    labelText: root.showLabel ? Schedule.barLabel(root.secondsLeft) : ""
    slotSize: Style.bar.iconSlot + (root.showLabel ? Math.ceil(labelMetrics.advanceWidth) + Style.space(4) : 0)
    active: !!root.service && root.service.warning
    dimmed: root.held
    tooltipText: root.opened || !root.service ? ""
      : root.paused ? tr.t("bar.paused")
      : root.held ? statusLine()
      : tr.t("bar.tooltip")
          .arg(tr.t(root.service.upcomingKind === "long" ? "kind.long" : "kind.mini"))
          .arg(Schedule.clock(root.secondsLeft))

    onPressed: function(b) {
      if (!root.service) return
      if (b === Qt.RightButton) root.service.togglePause()
      else if (b === Qt.MiddleButton) root.service.startBreak()
      else root.toggle()
    }
  }

  function statusLine() {
    var s = service
    if (!s) return ""
    switch (s.holdReason) {
    case "paused":
      return s.store.pausedUntil === -1 ? tr.t("status.pausedForever")
        : tr.t("status.pausedUntil").arg(
            new Date(s.store.pausedUntil).toLocaleTimeString(Qt.locale(Commons.I18n.formatLocale), Locale.ShortFormat))
    case "off": return tr.t("status.off")
    case "idle": return tr.t("status.idle")
    case "dnd": return tr.t("status.dnd")
    }
    return tr.t("status.next").arg(tr.t(s.upcomingKind === "long" ? "kind.long" : "kind.mini"))
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened && !!root.service
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(420))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: Item {
      id: body
      implicitHeight: column.implicitHeight
      focus: true
      Keys.onEscapePressed: root.close()
      Keys.onTabPressed: root.tab = root.tab === "status" ? "settings" : root.tab === "settings" ? "stats" : "status"

      Column {
        id: column
        width: parent.width
        spacing: Style.space(14)

        ButtonGroup {
          width: parent.width
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
          focusable: false
          options: [
            { value: "status", label: tr.t("tab.status") },
            { value: "settings", label: tr.t("tab.settings") },
            { value: "stats", label: tr.t("tab.stats") }
          ]
          value: root.tab
          onChanged: function(v) { root.tab = v }
        }

        StatusView {
          visible: root.tab === "status"
          width: parent.width
          service: root.service
          strings: tr
          bar: root.bar
          statusText: root.statusLine()
        }

        SettingsView {
          visible: root.tab === "settings"
          width: parent.width
          service: root.service
          strings: tr
          bar: root.bar
          maxHeight: Math.max(Style.space(240), panel.availableCardHeight - Style.space(120))
        }

        StatsView {
          visible: root.tab === "stats"
          width: parent.width
          service: root.service
          strings: tr
          bar: root.bar
        }
      }
    }
  }
}
