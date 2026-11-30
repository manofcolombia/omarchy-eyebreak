import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Panel tab: every setting, saved straight to this widget's entry in
// ~/.config/omarchy/shell.json. Scrolls when taller than the screen allows.
Flickable {
  id: root

  property var service: null
  property var strings: null
  property var bar: null
  property real maxHeight: Style.space(560)

  readonly property var cfg: service ? service.cfg : ({})
  readonly property color fg: bar ? bar.foreground : Commons.Color.foreground
  readonly property string ff: bar ? bar.fontFamily : Style.font.family

  function set(key, value) { if (service) service.setSetting(key, value) }

  implicitHeight: Math.min(form.implicitHeight, maxHeight)
  contentHeight: form.implicitHeight
  contentWidth: width
  clip: true
  boundsBehavior: Flickable.StopAtBounds

  Column {
    id: form
    width: root.width
    spacing: Style.space(6)

    Header { text: root.strings.t("settings.mini") }
    SwitchRow { label: root.strings.t("settings.enabled"); key: "miniEnabled" }
    NumberRow { label: root.strings.t("settings.every"); key: "miniInterval"; from: 1; to: 240; unit: "settings.unit.min" }
    NumberRow { label: root.strings.t("settings.duration"); key: "miniDuration"; from: 5; to: 600; unit: "settings.unit.sec" }
    NumberRow { label: root.strings.t("settings.notify"); key: "miniNotify"; from: 0; to: 120; unit: "settings.unit.sec" }
    NumberRow { label: root.strings.t("settings.postpone"); key: "miniPostpone"; from: 1; to: 60; unit: "settings.unit.min" }

    Header { text: root.strings.t("settings.long") }
    SwitchRow { label: root.strings.t("settings.enabled"); key: "longEnabled" }
    NumberRow { label: root.strings.t("settings.after"); key: "longAfter"; from: 0; to: 20; unit: "settings.unit.minis" }
    NumberRow { label: root.strings.t("settings.duration"); key: "longDuration"; from: 1; to: 60; unit: "settings.unit.min" }
    NumberRow { label: root.strings.t("settings.notify"); key: "longNotify"; from: 0; to: 300; unit: "settings.unit.sec" }
    NumberRow { label: root.strings.t("settings.postpone"); key: "longPostpone"; from: 1; to: 60; unit: "settings.unit.min" }

    Header { text: root.strings.t("settings.behavior") }
    SwitchRow { label: root.strings.t("settings.strict"); key: "strict" }
    NumberRow { label: root.strings.t("settings.postponeLimit"); key: "postponeLimit"; from: 0; to: 10; unit: "settings.unit.times"; enabled: !root.cfg.strict }
    SwitchRow { label: root.strings.t("settings.natural"); key: "naturalBreaks" }
    NumberRow { label: root.strings.t("settings.naturalIdle"); key: "naturalIdle"; from: 1; to: 120; unit: "settings.unit.min"; enabled: root.cfg.naturalBreaks }
    SwitchRow { label: root.strings.t("settings.dnd"); key: "respectDnd" }
    SwitchRow { label: root.strings.t("settings.sounds"); key: "sounds" }
    NumberRow { label: root.strings.t("settings.morning"); key: "morningHour"; from: 0; to: 23; unit: "settings.unit.oclock" }

    Header { text: root.strings.t("settings.ideas") }
    SwitchRow { label: root.strings.t("settings.showIdeas"); key: "ideas" }
    SwitchRow { label: root.strings.t("settings.fortune"); key: "fortune"; enabled: root.cfg.ideas }

    Item {
      width: parent.width
      implicitHeight: Math.max(fortuneNote.implicitHeight, installButton.visible ? installButton.implicitHeight : 0)

      Text {
        id: fortuneNote
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.right: installButton.visible ? installButton.left : parent.right
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        wrapMode: Text.Wrap
        text: root.strings.t(root.service && root.service.fortuneAvailable ? "settings.fortuneOn" : "settings.fortuneOff")
        color: Qt.darker(root.fg, 1.4)
        font.family: root.ff
        font.pixelSize: Style.font.caption
      }

      Button {
        id: installButton
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: !!root.service && !root.service.fortuneAvailable
        bordered: true
        fontSize: Style.font.bodySmall
        foreground: root.fg
        fontFamily: root.ff
        text: root.strings.t("settings.fortuneInstall")
        // The panel re-checks for fortune when it next opens.
        // Fixed command. pacman lists the package and asks [Y/n] before installing.
        onClicked: if (root.bar) root.bar.run("omarchy-launch-floating-terminal-with-presentation 'sudo pacman -S --needed fortune-mod'")
      }
    }

    Header { text: root.strings.t("settings.bar") }
    SwitchRow { label: root.strings.t("settings.countdown"); key: "showCountdown" }

    Item { width: 1; height: Style.space(6) }

    Item {
      width: parent.width
      implicitHeight: defaultsButton.implicitHeight

      Text {
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.right: defaultsButton.left
        anchors.rightMargin: Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideRight
        text: root.strings.t("settings.where")
        color: Qt.darker(root.fg, 1.4)
        font.family: root.ff
        font.pixelSize: Style.font.caption
      }

      Button {
        id: defaultsButton
        anchors.right: parent.right
        bordered: true
        fontSize: Style.font.bodySmall
        foreground: root.fg
        fontFamily: root.ff
        text: root.strings.t("settings.defaults")
        onClicked: if (root.service) root.service.restoreDefaults()
      }
    }
  }

  component Header: PanelSectionHeader {
    foreground: root.fg
    fontFamily: root.ff
    topPadding: Style.space(8)
  }

  component RowLabel: Text {
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: root.fg
    font.family: root.ff
    font.pixelSize: Style.font.body
  }

  component SwitchRow: Item {
    id: sw
    property string label: ""
    property string key: ""
    width: form.width
    implicitHeight: toggle.implicitHeight
    opacity: enabled ? 1 : 0.45

    RowLabel {
      anchors.left: parent.left
      anchors.right: toggle.left
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      text: sw.label
    }

    ToggleSwitch {
      id: toggle
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      checked: root.cfg[sw.key] === true
      interactive: sw.enabled
      cursorRing: false
      foreground: root.fg
      onToggled: root.set(sw.key, !checked)
    }
  }

  component NumberRow: Item {
    id: nr
    property string label: ""
    property string key: ""
    property int from: 0
    property int to: 100
    property string unit: ""
    width: form.width
    implicitHeight: field.implicitHeight
    opacity: enabled ? 1 : 0.45

    RowLabel {
      anchors.left: parent.left
      anchors.right: field.left
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
      text: nr.label
    }

    NumberField {
      id: field
      anchors.right: unitLabel.left
      anchors.rightMargin: Style.space(6)
      anchors.verticalCenter: parent.verticalCenter
      from: nr.from
      to: nr.to
      value: Number(root.cfg[nr.key]) || 0
      foreground: root.fg
      fontFamily: root.ff
      onModified: function(v) { root.set(nr.key, v) }
    }

    RowLabel {
      id: unitLabel
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(84)
      text: root.strings.t(nr.unit)
      color: Qt.darker(root.fg, 1.4)
      font.pixelSize: Style.font.bodySmall
    }
  }
}
