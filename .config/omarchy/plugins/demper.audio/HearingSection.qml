import QtQuick
import qs.Ui
import qs.Commons
import qs.Commons as Commons

// The audio panel's hearing protection: the cap for the current output, where
// its number came from, and the controls to set or find it.
Column {
  id: section

  required property var guard
  required property var bar

  spacing: Style.space(8)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property color dim: Qt.darker(bar.foreground, 1.4)

  function originText() {
    var d = guard.device
    if (!d) return ""
    if (d.origin === "manual") return strings.t("hearing.origin.manual")
    if (d.origin === "ai") return strings.t("hearing.origin.ai")
    return ""
  }

  function statusText() {
    if (guard.deviceName === "") return strings.t("hearing.noOutput")
    if (guard.lookupBusy) return strings.t("hearing.searching").arg(guard.deviceName)
    if (!guard.hasData) {
      return guard.lookupSupported
        ? strings.t("hearing.noData").arg(guard.deviceName)
        : strings.t("hearing.notHeadphones").arg(guard.deviceName)
    }
    if (!guard.usable)
      return strings.t("hearing.passiveOnly")
        .arg(Commons.I18n.formatNumber(guard.sensitivity, 1))
        .arg(guard.device.reference)
    return strings.t("hearing.sensitivity")
      .arg(guard.deviceName)
      .arg(Commons.I18n.formatNumber(guard.sensitivity, 0))
      .arg(originText())
  }

  function capText() {
    if (!guard.usable) return ""
    var now = guard.maxSplAt(guard.currentVolume)
    var cap = strings.t("hearing.cap").arg(Commons.I18n.formatNumber(Math.round(guard.capVolume * 100)))
    var level = guard.currentVolume > 0
      ? strings.t("hearing.now").arg(Commons.I18n.formatNumber(Math.round(now)))
      : ""
    if (!guard.enabled) return level
    return level === "" ? cap : cap + " · " + level
  }

  // ---- header: title · switch ----
  Item {
    width: parent.width
    implicitHeight: Math.max(header.implicitHeight, enableSwitch.implicitHeight)

    PanelSectionHeader {
      id: header
      text: strings.t("hearing.title")
      foreground: section.bar.foreground
      fontFamily: section.bar.fontFamily
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
    }

    ToggleSwitch {
      id: enableSwitch
      checked: section.guard.enabled
      foreground: section.bar.foreground
      cursorRing: false
      anchors.right: parent.right
      anchors.rightMargin: Style.space(6)
      anchors.verticalCenter: parent.verticalCenter
      onToggled: section.guard.setEnabled(!section.guard.enabled)
    }
  }

  // ---- device and where its number came from ----
  Text {
    width: parent.width
    leftPadding: Style.space(6)
    rightPadding: Style.space(6)
    textFormat: Text.PlainText
    text: section.statusText()
    color: section.bar.foreground
    font.family: section.bar.fontFamily
    font.pixelSize: Style.font.bodySmall
    wrapMode: Text.Wrap
  }

  // ---- target ----
  Item {
    width: parent.width
    implicitHeight: targetGroup.implicitHeight
    opacity: section.guard.enabled ? 1 : 0.5

    Text {
      textFormat: Text.PlainText
      text: strings.t("hearing.limit")
      color: section.dim
      font.family: section.bar.fontFamily
      font.pixelSize: Style.font.bodySmall
      anchors.left: parent.left
      anchors.leftMargin: Style.space(6)
      anchors.verticalCenter: parent.verticalCenter
    }

    Row {
      id: targetGroup
      anchors.right: parent.right
      anchors.rightMargin: Style.space(6)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(4)

      PanelActionButton {
        iconText: "󰍴"
        tooltipText: strings.t("hearing.limitLower")
        foreground: section.bar.foreground
        fontFamily: section.bar.fontFamily
        onClicked: section.guard.setTarget(Math.round(section.guard.target) - 1)
      }

      Text {
        textFormat: Text.PlainText
        text: Commons.I18n.formatNumber(Math.round(section.guard.target)) + " dB"
        color: section.bar.foreground
        font.family: section.bar.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: true
        width: Style.space(52)
        horizontalAlignment: Text.AlignHCenter
        anchors.verticalCenter: parent.verticalCenter
      }

      PanelActionButton {
        iconText: "󰐕"
        tooltipText: strings.t("hearing.limitRaise")
        foreground: section.bar.foreground
        fontFamily: section.bar.fontFamily
        onClicked: section.guard.setTarget(Math.round(section.guard.target) + 1)
      }
    }
  }

  Text {
    visible: text !== ""
    width: parent.width
    leftPadding: Style.space(6)
    rightPadding: Style.space(6)
    textFormat: Text.PlainText
    text: section.capText()
    color: section.dim
    font.family: section.bar.fontFamily
    font.pixelSize: Style.font.caption
    font.bold: true
    wrapMode: Text.Wrap
  }

  // ---- manual sensitivity · AI lookup ----
  Item {
    width: parent.width
    implicitHeight: Math.max(minusButton.implicitHeight, lookupButton.implicitHeight)
    visible: section.guard.deviceName !== "" && !section.guard.usable

    Row {
      anchors.left: parent.left
      anchors.leftMargin: Style.space(6)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(4)

      PanelActionButton {
        id: minusButton
        iconText: "󰍴"
        tooltipText: strings.t("hearing.lower")
        foreground: section.bar.foreground
        fontFamily: section.bar.fontFamily
        onClicked: section.guard.nudgeSensitivity(-1)
      }

      Text {
        textFormat: Text.PlainText
        text: section.guard.usable
          ? Commons.I18n.formatNumber(section.guard.sensitivity, 0) + " dB"
          : "— dB"
        color: section.bar.foreground
        font.family: section.bar.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: true
        width: Style.space(52)
        horizontalAlignment: Text.AlignHCenter
        anchors.verticalCenter: parent.verticalCenter
      }

      PanelActionButton {
        iconText: "󰐕"
        tooltipText: strings.t("hearing.raise")
        foreground: section.bar.foreground
        fontFamily: section.bar.fontFamily
        onClicked: section.guard.nudgeSensitivity(1)
      }
    }

    Button {
      id: lookupButton
      anchors.right: parent.right
      anchors.rightMargin: Style.space(6)
      anchors.verticalCenter: parent.verticalCenter
      visible: section.guard.lookupSupported
      enabled: !section.guard.lookupBusy
      iconText: "󰚩"
      iconSpinning: false
      text: section.guard.lookupBusy ? strings.t("hearing.searchingShort") : strings.t("hearing.lookup")
      tooltipText: strings.t("hearing.lookupTip")
      foreground: section.bar.foreground
      fontFamily: section.bar.fontFamily
      fontSize: Style.font.bodySmall
      bordered: true
      onClicked: section.guard.lookup()
    }
  }

  // ---- lookup error ----
  Text {
    visible: text !== ""
    width: parent.width
    leftPadding: Style.space(6)
    rightPadding: Style.space(6)
    textFormat: Text.PlainText
    text: section.guard.lookupError !== "" && !section.guard.usable
      ? strings.t("hearing.error").arg(section.guard.lookupError)
      : ""
    color: section.bar.urgent || section.dim
    font.family: section.bar.fontFamily
    font.pixelSize: Style.font.caption
    wrapMode: Text.Wrap
    maximumLineCount: 4
    elide: Text.ElideRight
  }
}
