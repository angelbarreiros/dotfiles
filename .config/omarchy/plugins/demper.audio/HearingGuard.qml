import QtQuick
import Quickshell
import Quickshell.Io

// Hearing protection for the output that really makes the sound.
//
// A headphone's spec "X dB SPL (1 kHz / 0 dBFS)" says how loud a full-scale
// signal plays at the device's maximum volume. PipeWire's volume is cubic, so
// at volume v the loudest possible sound is
//
//   X + 60·log10(v)  dB SPL
//
// Keeping that at or under the target gives the highest allowed volume,
// 10^((target − X) / 60), which this caps the sink to, whatever moves it: the
// panel slider, the volume keys, or another app.
//
// Sensitivities are per model and kept in ~/.local/state/demper-audio/hearing.json,
// found by Claude with web search (hearing-lookup.sh) or set by hand.
Item {
  id: guard
  visible: false

  // The sink whose volume the panel shows: the physical output.
  property var sink: null

  property bool enabled: true
  property real target: 80
  property var devices: ({})

  property bool lookupBusy: false
  property string lookupKey: ""
  property string lookupError: ""
  property bool loaded: false

  readonly property string statePath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state"))
    + "/demper-audio/hearing.json"
  readonly property string lookupScript: String(Qt.resolvedUrl("hearing-lookup.sh")).replace(/^file:\/\//, "")

  readonly property string sinkName: sink ? String(sink.name || "") : ""
  readonly property string deviceName: sink ? String(sink.description || sink.nickname || sink.name || "") : ""

  // bluetooth and usb headphones carry their own DAC and amplifier, so the
  // 0 dBFS figure is the whole chain; an analog jack or HDMI is not.
  readonly property string bus: {
    if (sinkName.indexOf("bluez_output.") === 0) return "bluetooth"
    if (sinkName.indexOf("alsa_output.usb-") === 0) return "usb"
    if (sinkName.toLowerCase().indexOf("hdmi") >= 0) return "hdmi"
    if (sinkName.indexOf("alsa_output.") === 0) return "analog"
    return "other"
  }
  readonly property bool lookupSupported: bus === "bluetooth" || bus === "usb"

  readonly property string deviceKey: deviceName === "" ? "" : bus + ":" + deviceName
  readonly property var device: deviceKey !== "" && devices[deviceKey] ? devices[deviceKey] : null
  readonly property bool hasData: !!device && Number(device.sensitivity) > 0
  readonly property bool usable: hasData && device.reference === "0dBFS"
  readonly property real sensitivity: hasData ? Number(device.sensitivity) : 0

  readonly property bool active: enabled && usable && !!sink && !!sink.audio
  readonly property real capVolume: active
    ? Math.max(0, Math.min(1, Math.pow(10, (target - sensitivity) / 60)))
    : 1

  readonly property real currentVolume: sink && sink.audio ? sink.audio.volume : 0
  // Loudest possible level at the current volume, for display.
  function maxSplAt(volume) {
    if (!usable || volume <= 0) return 0
    return sensitivity + 60 * Math.log(volume) / Math.LN10
  }

  function clampVolume(v) {
    return active ? Math.min(v, capVolume) : v
  }

  function enforce() {
    if (!active || !sink || !sink.audio) return
    if (sink.audio.volume > capVolume + 0.001) sink.audio.volume = capVolume
  }

  onCapVolumeChanged: enforce()
  onCurrentVolumeChanged: enforce()

  // ---- settings ----

  function setEnabled(on) { enabled = on; save() }
  function setTarget(db) { target = Math.max(60, Math.min(100, db)); save() }

  function setDevice(key, entry) {
    var next = {}
    for (var k in devices) next[k] = devices[k]
    if (entry) next[key] = entry
    else delete next[key]
    devices = next
    save()
  }

  function nudgeSensitivity(delta) {
    if (deviceKey === "") return
    var base = hasData && usable ? sensitivity : 100
    setDevice(deviceKey, {
      sensitivity: Math.max(80, Math.min(135, Math.round(base + delta))),
      reference: "0dBFS",
      origin: "manual",
      model: device && device.model ? device.model : deviceName,
      source: "",
      note: ""
    })
  }

  function forgetDevice() {
    if (deviceKey !== "") setDevice(deviceKey, null)
  }

  // ---- AI lookup ----

  function lookup() {
    if (lookupBusy || deviceKey === "") return
    lookupKey = deviceKey
    lookupError = ""
    lookupBusy = true
    lookupProc.command = ["bash", lookupScript, deviceName, bus]
    lookupProc.running = true
  }

  function finishLookup(text) {
    lookupBusy = false
    var answer = null
    try { answer = JSON.parse(String(text || "").trim()) } catch (e) { answer = null }
    if (!answer || typeof answer !== "object") { lookupError = "invalid answer"; return }
    if (!answer.ok) { lookupError = String(answer.error || "not found").slice(0, 240); return }
    var sens = Number(answer.sensitivity)
    if (!(sens >= 80 && sens <= 135)) { lookupError = "implausible sensitivity"; return }
    setDevice(lookupKey, {
      sensitivity: sens,
      reference: String(answer.reference || "unknown"),
      origin: "ai",
      model: String(answer.model || "").slice(0, 80),
      source: String(answer.source || "").slice(0, 300),
      confidence: String(answer.confidence || "low"),
      note: String(answer.note || "").slice(0, 240)
    })
  }

  Process {
    id: lookupProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: guard.finishLookup(text)
    }
    onExited: function(code) {
      if (guard.lookupBusy) { guard.lookupBusy = false; guard.lookupError = "lookup exited (" + code + ")" }
    }
  }

  // ---- persistence ----

  function save() {
    if (!loaded) return
    stateFile.setText(JSON.stringify({
      enabled: enabled,
      target: target,
      devices: devices
    }, null, 2) + "\n")
  }

  function applyState(raw) {
    var data = null
    try { data = JSON.parse(raw) } catch (e) { data = null }
    if (data && typeof data === "object") {
      enabled = data.enabled !== false
      var t = Number(data.target)
      target = t >= 60 && t <= 100 ? t : 80
      var list = {}
      var src = data.devices && typeof data.devices === "object" ? data.devices : {}
      for (var k in src) {
        var d = src[k]
        if (!d || typeof d !== "object") continue
        var s = Number(d.sensitivity)
        if (!(s >= 80 && s <= 135)) continue
        list[String(k).slice(0, 160)] = d
      }
      devices = list
    }
    loaded = true
    enforce()
  }

  Process {
    id: mkdirProc
    command: ["mkdir", "-p", guard.statePath.replace(/\/[^\/]*$/, "")]
  }

  FileView {
    id: stateFile
    path: guard.statePath
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: guard.applyState(text())
    onLoadFailed: { guard.loaded = true; mkdirProc.running = true }
    onFileChanged: reload()
  }
}
