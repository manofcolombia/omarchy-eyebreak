import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Schedule.js" as Schedule

// Panel tab: what's next, quick actions, and pause controls.
Column {
  id: root

  property var service: null
  property var strings: null
  property var bar: null
  property string statusText: ""

  readonly property color fg: bar ? bar.foreground : Commons.Color.foreground
  readonly property string ff: bar ? bar.fontFamily : Style.font.family
  readonly property bool running: !!service && service.holdReason === ""
  readonly property int minisLeft: service ? Math.max(0, service.cfg.longAfter - service.minisSinceLong) : 0

  spacing: Style.space(12)

  // Hero: icon · status · countdown
  Item {
    width: parent.width
    implicitHeight: Math.max(heroIcon.implicitHeight, heroText.implicitHeight, heroClock.implicitHeight)

    Text {
      id: heroIcon
      textFormat: Text.PlainText
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      text: root.service && root.service.paused ? "󰈉" : (root.service && root.service.upcomingKind === "long" ? "󰖃" : "󰈈")
      color: root.fg
      font.family: root.ff
      font.pixelSize: Style.font.display
    }

    Column {
      id: heroText
      anchors.left: heroIcon.right
      anchors.leftMargin: Style.space(14)
      anchors.right: heroClock.left
      anchors.rightMargin: Style.space(10)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(2)

      Text {
        width: parent.width
        textFormat: Text.PlainText
        elide: Text.ElideRight
        text: root.statusText
        color: root.fg
        font.family: root.ff
        font.pixelSize: Style.font.title
        font.bold: true
      }

      Text {
        width: parent.width
        textFormat: Text.PlainText
        elide: Text.ElideRight
        visible: root.running && root.service.cfg.longEnabled && root.service.cfg.miniEnabled
        text: root.minisLeft === 0 ? root.strings.t("status.longNext")
          : root.strings.tn("status.longAfter", root.minisLeft).arg(Commons.I18n.formatNumber(root.minisLeft))
        color: Qt.darker(root.fg, 1.4)
        font.family: root.ff
        font.pixelSize: Style.font.caption
      }
    }

    Text {
      id: heroClock
      textFormat: Text.PlainText
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      visible: !!root.service && root.service.holdReason !== "paused" && root.service.holdReason !== "off"
      text: root.service ? Schedule.clock(root.service.secondsUntilBreak) : ""
      color: root.fg
      opacity: root.running ? 1 : 0.5
      font.family: root.ff
      font.pixelSize: Style.font.displayLarge
      font.bold: true
    }
  }

  // Progress through the current slot
  Rectangle {
    width: parent.width
    height: Style.space(6)
    radius: height / 2
    color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.12)
    Rectangle {
      height: parent.height
      radius: parent.radius
      color: root.service && root.service.warning ? Commons.Color.urgent : root.fg
      width: Math.max(parent.height, parent.width * (root.service ? root.service.slotProgress : 0))
    }
  }

  Row {
    id: actions
    width: parent.width
    spacing: Style.space(6)
    readonly property real cell: (width - spacing * 3) / 4

    ActionButton {
      text: root.strings.t("status.miniNow"); iconText: "󰈈"
      enabled: !root.service.paused && root.service.cfg.miniEnabled
      onClicked: root.service.startBreak("mini")
    }
    ActionButton {
      text: root.strings.t("status.longNow"); iconText: "󰖃"
      enabled: !root.service.paused && root.service.cfg.longEnabled
      onClicked: root.service.startBreak("long")
    }
    ActionButton {
      text: root.strings.t("status.skipNext"); iconText: "󰒭"
      enabled: root.running
      onClicked: root.service.skipNext()
    }
    ActionButton {
      text: root.strings.t("status.reset"); iconText: "󰑐"
      enabled: !root.service.paused
      onClicked: root.service.resetBreaks()
    }
  }

  PanelSeparator { width: parent.width; foreground: root.fg }

  PanelSectionHeader {
    text: root.strings.t(root.service && root.service.paused ? "status.resume" : "status.pause")
    foreground: root.fg
    fontFamily: root.ff
  }

  Button {
    visible: !!root.service && root.service.paused
    width: parent.width
    bordered: true
    iconText: "󰐊"
    text: root.strings.t("status.resume")
    foreground: root.fg
    fontFamily: root.ff
    onClicked: root.service.resume()
  }

  Grid {
    id: pauseGrid
    visible: !!root.service && !root.service.paused
    width: parent.width
    columns: 3
    spacing: Style.space(6)
    readonly property real cell: (width - spacing * (columns - 1)) / columns

    Repeater {
      model: [
        { value: 30, label: root.strings.t("status.minutes").arg(Commons.I18n.formatNumber(30)) },
        { value: 60, label: root.strings.tn("status.hours", 1).arg(Commons.I18n.formatNumber(1)) },
        { value: 120, label: root.strings.tn("status.hours", 2).arg(Commons.I18n.formatNumber(2)) },
        { value: 300, label: root.strings.tn("status.hours", 5).arg(Commons.I18n.formatNumber(5)) },
        { value: "morning", label: root.strings.t("status.morning") },
        { value: -1, label: root.strings.t("status.forever") }
      ]
      Button {
        required property var modelData
        width: pauseGrid.cell
        bordered: true
        text: modelData.label
        fontSize: Style.font.bodySmall
        foreground: root.fg
        fontFamily: root.ff
        onClicked: root.service.pause(modelData.value)
      }
    }
  }

  component ActionButton: Button {
    width: actions.cell
    bordered: true
    iconSize: Style.font.title
    fontSize: Style.font.bodySmall
    foreground: root.fg
    fontFamily: root.ff
    opacity: enabled ? 1 : 0.4
  }
}
