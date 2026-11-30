import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Schedule.js" as Schedule

// Panel tab: today's numbers and the last seven days.
Column {
  id: root

  property var service: null
  property var strings: null
  property var bar: null

  readonly property color fg: bar ? bar.foreground : Commons.Color.foreground
  readonly property string ff: bar ? bar.fontFamily : Style.font.family
  // Recomputed when the day's data changes, not on every clock tick.
  readonly property var stats: service ? service.store : ({ days: {} })
  readonly property string todayKey: service ? service.todayKey : ""
  readonly property var today: { todayKey; return Schedule.day(stats, Date.now()) }
  readonly property var week: { todayKey; return Schedule.lastDays(stats, Date.now(), 7) }
  readonly property int weekMax: {
    var m = 1
    for (var i = 0; i < week.length; i++) m = Math.max(m, week[i].taken + week[i].skipped)
    return m
  }
  readonly property real compliance: Schedule.compliance(today)
  readonly property int streak: { todayKey; return Schedule.streak(stats, Date.now()) }

  function minutes(sec) {
    return sec < 60 ? Commons.I18n.formatNumber(sec) + " s"
      : Commons.I18n.formatNumber(Math.round(sec / 60)) + " " + strings.t("settings.unit.min")
  }

  spacing: Style.space(12)

  PanelSectionHeader { text: root.strings.t("stats.today"); foreground: root.fg; fontFamily: root.ff }

  Row {
    id: tiles
    width: parent.width
    spacing: Style.space(6)
    readonly property real cell: (width - spacing * 3) / 4

    Tile { value: root.today.mini + root.today.long; label: root.strings.t("stats.taken") }
    Tile { value: root.today.skipped; label: root.strings.t("stats.skipped") }
    Tile { value: root.today.postponed; label: root.strings.t("stats.postponed") }
    Tile { value: root.today.natural; label: root.strings.t("stats.natural") }
  }

  Column {
    width: parent.width
    spacing: Style.spacing.labelGap
    InfoPair { label: root.strings.t("stats.rest"); value: root.minutes(root.today.restSec) }
    InfoPair {
      label: root.strings.t("stats.compliance")
      value: root.compliance < 0 ? root.strings.t("stats.none")
        : Commons.I18n.formatNumber(Math.round(root.compliance * 100)) + "%"
    }
    InfoPair {
      label: root.strings.t("stats.streak")
      value: root.strings.tn("stats.days", root.streak).arg(Commons.I18n.formatNumber(root.streak))
    }
  }

  PanelSeparator { width: parent.width; foreground: root.fg }

  PanelSectionHeader { text: root.strings.t("stats.week"); foreground: root.fg; fontFamily: root.ff }

  // Bars: taken (solid) stacked under skipped (urgent), per day.
  Row {
    id: chart
    width: parent.width
    height: Style.space(96)
    spacing: Style.space(8)
    readonly property real cell: (width - spacing * 6) / 7

    Repeater {
      model: root.week
      Column {
        required property var modelData
        width: chart.cell
        height: chart.height
        spacing: Style.space(4)

        Item {
          id: plot
          width: parent.width
          height: parent.height - dayLabel.implicitHeight - parent.spacing

          Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: Math.max(2, plot.height * (modelData.taken + modelData.skipped) / root.weekMax)
            radius: Style.space(2)
            color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.12)

            Rectangle {
              anchors.bottom: parent.bottom
              width: parent.width
              height: plot.height * modelData.taken / root.weekMax
              radius: parent.radius
              color: root.fg
            }
            Rectangle {
              anchors.top: parent.top
              width: parent.width
              height: plot.height * modelData.skipped / root.weekMax
              radius: parent.radius
              color: Commons.Color.urgent
            }
          }
        }

        Text {
          id: dayLabel
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          textFormat: Text.PlainText
          text: Qt.locale(Commons.I18n.formatLocale).dayName(new Date(modelData.ms).getDay(), Locale.ShortFormat)
          color: modelData.key === root.todayKey ? root.fg : Qt.darker(root.fg, 1.4)
          font.family: root.ff
          font.pixelSize: Style.font.caption
          font.bold: modelData.key === root.todayKey
        }
      }
    }
  }

  Row {
    spacing: Style.space(14)
    Legend { swatch: root.fg; text: root.strings.t("stats.taken") }
    Legend { swatch: Commons.Color.urgent; text: root.strings.t("stats.skipped") }
  }

  component Tile: Rectangle {
    property int value: 0
    property string label: ""
    width: tiles.cell
    implicitHeight: tileCol.implicitHeight + Style.space(16)
    radius: Style.cornerRadius
    color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.06)

    Column {
      id: tileCol
      anchors.centerIn: parent
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: Commons.I18n.formatNumber(value)
        color: root.fg
        font.family: root.ff
        font.pixelSize: Style.font.display
        font.bold: true
      }
      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: label
        color: Qt.darker(root.fg, 1.4)
        font.family: root.ff
        font.pixelSize: Style.font.caption
      }
    }
  }

  component InfoPair: Item {
    property string label: ""
    property string value: ""
    width: root.width
    implicitHeight: Math.max(l.implicitHeight, v.implicitHeight)
    Text {
      id: l
      textFormat: Text.PlainText
      text: label
      color: root.fg
      opacity: 0.6
      font.family: root.ff
      font.pixelSize: Style.font.bodySmall
    }
    Text {
      id: v
      anchors.right: parent.right
      textFormat: Text.PlainText
      text: value
      color: root.fg
      font.family: root.ff
      font.pixelSize: Style.font.bodySmall
    }
  }

  component Legend: Row {
    property color swatch: "white"
    property string text: ""
    spacing: Style.space(6)
    Rectangle { width: Style.space(10); height: width; radius: 2; color: swatch; anchors.verticalCenter: parent.verticalCenter }
    Text {
      textFormat: Text.PlainText
      text: parent.text
      color: Qt.darker(root.fg, 1.4)
      font.family: root.ff
      font.pixelSize: Style.font.caption
    }
  }
}
