import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Schedule.js" as Schedule

// Heads-up shown before a break (Stretchly's "preparing for break"), at the
// top centre of each monitor. Never takes the keyboard.
PanelWindow {
  id: win

  required property var modelData
  property var service: null
  property var strings: null

  readonly property string kind: service ? service.upcomingKind : "mini"

  screen: modelData
  anchors.top: true
  margins.top: Style.gapsOut
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "look-away-toast"
  color: "transparent"
  implicitWidth: card.implicitWidth
  implicitHeight: card.implicitHeight

  Rectangle {
    id: card
    anchors.fill: parent
    implicitWidth: row.implicitWidth + Style.space(32)
    implicitHeight: row.implicitHeight + Style.space(20)
    radius: Style.cornerRadius
    color: Commons.Color.popups.background
    border.color: Commons.Color.popups.border
    border.width: Math.max(1, Style.space(2))

    opacity: 0
    scale: 0.97
    Component.onCompleted: { opacity = 1; scale = 1 }
    Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
    Behavior on scale {
      NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    }

    Row {
      id: row
      anchors.centerIn: parent
      spacing: Style.space(12)

      Text {
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        text: win.kind === "long" ? "󰖃" : "󰈈"
        color: Commons.Color.accent
        font.family: Style.font.family
        font.pixelSize: Style.font.iconLarge
      }

      Text {
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        text: win.strings.t("toast.soon")
          .arg(win.strings.t(win.kind === "long" ? "kind.long" : "kind.mini"))
          .arg(Schedule.clock(win.service.secondsUntilBreak))
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
      }

      Button {
        anchors.verticalCenter: parent.verticalCenter
        visible: win.service.canPostpone
        bordered: true
        fontSize: Style.font.bodySmall
        text: win.strings.t("break.postpone").arg(win.strings.t("status.minutes")
          .arg(Commons.I18n.formatNumber(win.kind === "long" ? win.service.cfg.longPostpone : win.service.cfg.miniPostpone)))
        onClicked: win.service.postpone()
      }

      Button {
        anchors.verticalCenter: parent.verticalCenter
        bordered: true
        fontSize: Style.font.bodySmall
        text: win.strings.t("toast.startNow")
        onClicked: win.service.startBreak()
      }
    }
  }
}
