import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Schedule.js" as Schedule

// Full-screen break, one per monitor. Covers everything (overlay layer) and
// takes the keyboard so nothing underneath can be used until it ends.
PanelWindow {
  id: win

  required property var modelData
  property var service: null
  property var strings: null

  readonly property bool isLong: service && service.breakKind === "long"
  readonly property bool strict: service && service.cfg.strict

  screen: modelData
  anchors { top: true; left: true; bottom: true; right: true }
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.namespace: "look-away"
  color: "transparent"

  Rectangle {
    anchors.fill: parent
    color: Qt.rgba(Commons.Color.background.r, Commons.Color.background.g, Commons.Color.background.b, 0.96)
    focus: true
    Keys.onEscapePressed: if (!win.strict) win.service.finishBreak("skipped")

    NumberAnimation on opacity {
      from: 0; to: 1
      duration: Style.duration(180)
      easing.type: Easing.OutCubic
    }

    // Swallow clicks so nothing underneath receives them.
    MouseArea { anchors.fill: parent }

    Column {
      anchors.centerIn: parent
      width: Math.min(parent.width * 0.6, Style.space(720))
      spacing: Style.space(16)

      NumberAnimation on scale {
        from: 0.97; to: 1
        duration: Style.duration(180)
        easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut
      }

      PlainLabel {
        anchors.horizontalCenter: parent.horizontalCenter
        text: win.isLong ? "󰖃" : "󰈈"
        color: Commons.Color.accent
        font.pixelSize: Style.font.displayLarge * 2
      }

      PlainLabel {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: win.strings.t(win.isLong ? "kind.long" : "kind.mini").toUpperCase()
        color: Commons.Color.muted
        font.pixelSize: Style.font.caption
        font.bold: true
        font.letterSpacing: 2
      }

      PlainLabel {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        visible: text !== ""
        text: win.service.fortuneText !== "" ? ""
          : (win.service.ideaKey ? win.strings.t(win.service.ideaKey + ".title") : "")
        color: Commons.Color.foreground
        font.pixelSize: Style.font.displayLarge
        font.bold: true
      }

      PlainLabel {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        maximumLineCount: 8
        elide: Text.ElideRight
        visible: text !== ""
        text: win.service.fortuneText !== "" ? win.service.fortuneText
          : (win.service.ideaKey ? win.strings.t(win.service.ideaKey + ".text") : "")
        color: Commons.Color.foreground
        font.pixelSize: Style.font.display
        font.italic: win.service.fortuneText !== ""
      }

      PlainLabel {
        anchors.horizontalCenter: parent.horizontalCenter
        text: Schedule.clock(win.service.breakSecondsLeft)
        color: Commons.Color.accent
        font.pixelSize: Style.font.displayLarge * 1.5
        topPadding: Style.space(8)
      }

      Rectangle {
        width: parent.width
        height: Style.space(4)
        radius: height / 2
        color: Qt.rgba(Commons.Color.muted.r, Commons.Color.muted.g, Commons.Color.muted.b, 0.3)
        Rectangle {
          height: parent.height
          radius: parent.radius
          color: Commons.Color.accent
          width: parent.width * (win.service.breakTotalSeconds > 0
            ? 1 - win.service.breakSecondsLeft / win.service.breakTotalSeconds : 1)
        }
      }

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(10)
        visible: !win.strict

        Button {
          visible: win.service.canPostpone
          bordered: true
          text: win.strings.t("break.postpone").arg(win.strings.t("status.minutes")
            .arg(Commons.I18n.formatNumber(win.isLong ? win.service.cfg.longPostpone : win.service.cfg.miniPostpone)))
          onClicked: win.service.postpone()
        }

        Button {
          bordered: true
          text: win.strings.t("break.skip")
          tooltipText: win.strings.t("break.skipKey")
          onClicked: win.service.finishBreak("skipped")
        }
      }

      PlainLabel {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        visible: win.strict
        text: win.strings.t("break.strict")
        color: Commons.Color.muted
        font.pixelSize: Style.font.bodySmall
      }
    }
  }

  component PlainLabel: Text {
    textFormat: Text.PlainText
    font.family: Style.font.family
  }
}
