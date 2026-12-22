import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root
  moduleName: "custom.music-eq"
  ipcTarget: "custom.music-eq"

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color background: bar ? bar.background : Commons.Color.background
  readonly property color accent: Commons.Color.accent
  readonly property color dim: Qt.darker(foreground, 1.55)
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color hoverFill: bar ? Style.hoverFillFor(bar.foreground, accent) : "transparent"
  readonly property color selectedFill: bar ? Style.selectedFillFor(bar.foreground, accent) : "transparent"

  readonly property var mprisList: Mpris.players ? Mpris.players.values : []
  readonly property var activePlayer: {
    var fallback = null
    for (var i = 0; i < mprisList.length; i++) {
      var p = mprisList[i]
      if (!p) continue
      if (p.isPlaying) return p
      if (!fallback && (p.trackTitle || p.trackArtist)) fallback = p
    }
    return fallback || (mprisList.length > 0 ? mprisList[0] : null)
  }
  readonly property bool isPlaying: !!activePlayer && !!activePlayer.isPlaying
  readonly property string trackTitle: activePlayer ? (activePlayer.trackTitle || "No track") : "Nothing playing"
  readonly property string trackArtist: activePlayer ? (activePlayer.trackArtist || "") : ""
  readonly property string trackArtUrl: activePlayer && activePlayer.trackArtUrl ? String(activePlayer.trackArtUrl) : ""
  readonly property string playerIdentity: activePlayer ? (activePlayer.identity || activePlayer.desktopEntry || "Audio DSP") : "Audio DSP"

  property string dspBin: ""
  property bool engineAvailable: false
  property bool engineActive: false
  property bool eqBypass: false
  property bool dynamicEq: false
  property bool monoMode: false
  property bool swapChannels: false
  property string dynamicsMode: "off"
  property real balance: 0.0
  property string currentPreset: "Flat"
  property var bands: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
  property var spectrumBars: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

  readonly property var bandLabels: ["32", "64", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
  readonly property var presetNames: ["Flat", "Bass", "Treble", "Vocal", "Pop", "Rock", "Jazz", "Classic"]

  function presetValues(name) {
    if (name === "Flat")    return [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    if (name === "Bass")    return [5, 7, 5, 2, 1, 0, 0, 0, 1, 2]
    if (name === "Treble")  return [-2, -1, 0, 1, 2, 3, 4, 5, 6, 6]
    if (name === "Vocal")   return [-2, -1, 1, 3, 5, 5, 4, 2, 1, 0]
    if (name === "Pop")     return [2, 4, 2, 0, 1, 2, 4, 2, 1, 2]
    if (name === "Rock")    return [5, 4, 2, -1, -2, -1, 2, 4, 5, 6]
    if (name === "Jazz")    return [3, 3, 1, 1, 1, 1, 2, 1, 2, 3]
    if (name === "Classic") return [0, 1, 2, 2, 2, 2, 1, 2, 3, 4]
    return null
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function runCtl(args) {
    if (!engineAvailable) return
    ctlProc.command = ["sh", "-c", "\"$1\" start >/dev/null 2>&1; \"$1\" ctl " + args, "_", root.dspBin]
    ctlProc.running = true
  }

  function applyFullState() {
    var bStr = bands.map(function(v) { return Number(v).toFixed(1) }).join(" ")
    var cmd = "set " + bStr
      + " " + Number(balance).toFixed(2)
      + " " + (monoMode ? "1" : "0")
      + " " + (swapChannels ? "1" : "0")
      + " " + dynamicsMode
      + " " + (eqBypass ? "1" : "0")
      + " " + (dynamicEq ? "1" : "0")
    runCtl(cmd)
  }

  function selectPreset(name) {
    var vals = presetValues(name)
    if (!vals) return
    currentPreset = name
    bands = vals
    applyFullState()
  }

  function setBand(idx, val) {
    var next = bands.slice()
    next[idx] = Math.round(val * 2) / 2
    bands = next
    currentPreset = "Custom"
    applyFullState()
  }

  function parseGetLine(line) {
    var parts = line.trim().split(/\s+/)
    if (parts.length < 16 || parts[0] !== "set") return
    var nextBands = []
    for (var i = 1; i <= 10; i++) nextBands.push(parseFloat(parts[i]) || 0)
    bands = nextBands
    balance = parseFloat(parts[11]) || 0
    monoMode = parts[12] === "1"
    swapChannels = parts[13] === "1"
    dynamicsMode = (parts[14] === "balanced" || parts[14] === "night") ? parts[14] : "off"
    eqBypass = parts[15] === "1"
    dynamicEq = parts.length >= 17 && parts[16] === "1"

    var key = nextBands.map(function(v) { return Number(v) === Math.floor(Number(v)) ? String(Math.floor(Number(v))) : String(v) }).join(" ")
    var matched = "Custom"
    for (var j = 0; j < presetNames.length; j++) {
      var pName = presetNames[j]
      if (presetValues(pName).join(" ") === key) { matched = pName; break }
    }
    currentPreset = matched
  }

  function pollEngine() { probeProc.running = true }

  onOpenedChanged: {
    if (opened) {
      pollEngine()
      Qt.callLater(function() { if (panel.loadedContent) panel.loadedContent.forceActiveFocus() })
    }
  }

  Component.onCompleted: pollEngine()

  Process {
    id: probeProc
    command: ["sh", "-c", "BIN=$(command -v omarchy-dsp || command -v serpantinum-audio); [ -n \"$BIN\" ] && echo \"BIN:$BIN\" && \"$BIN\" start >/dev/null 2>&1 && (\"$BIN\" ctl get 2>/dev/null || echo STOPPED) || echo NO"]
    stdout: SplitParser {
      onRead: function(data) {
        var line = data.trim()
        if (line.indexOf("BIN:") === 0) { root.dspBin = line.slice(4); root.engineAvailable = true }
        else if (line === "NO") { root.engineAvailable = false; root.engineActive = false }
        else if (line === "STOPPED") root.engineActive = false
        else if (line.indexOf("set ") === 0) { root.engineActive = true; root.parseGetLine(line) }
      }
    }
  }

  Process { id: ctlProc; onExited: root.engineActive = true }

  Process {
    id: vizProc
    running: root.opened && root.engineAvailable && root.isPlaying
    command: [root.dspBin, "visualizer", "--bars", "24", "--framerate", "30", "--channels", "mono"]
    onRunningChanged: if (!running) root.spectrumBars = [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    stdout: SplitParser {
      onRead: function(line) {
        var trimmed = line.trim()
        if (trimmed.length < 3 || trimmed[0] !== "[") return
        try {
          var arr = JSON.parse(trimmed)
          if (Array.isArray(arr) && arr.length > 0) root.spectrumBars = arr
        } catch (e) {}
      }
    }
  }

  Timer {
    id: posTimer
    interval: 1000
    running: root.opened && root.isPlaying && !!root.activePlayer
    repeat: true
    onTriggered: if (root.activePlayer && root.activePlayer.position !== undefined) positionSlider.value = root.activePlayer.position
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    iconComponent: Component {
      Item {
        OpticalGlyph {
          anchors.centerIn: parent
          width: button.iconSize
          height: button.iconSize
          paintedSize: button.iconSize
          text: "♫"
          color: root.isPlaying ? root.accent : root.barForeground
          fontFamily: root.fontFamily
        }
      }
    }
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.MiddleButton && root.activePlayer) root.activePlayer.togglePlaying()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(420))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight, Style.space(620))

    content: PanelKeyCatcher {
      id: keyCatcher
      implicitHeight: mainCol.implicitHeight
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: mainCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        Column {
          id: mainCol
          width: flick.width
          spacing: Style.space(12)

          RowLayout {
            width: parent.width
            spacing: Style.space(12)

            //             BorderSurface {
            //               Layout.preferredWidth: Style.space(64)
            //               Layout.preferredHeight: Style.space(64)
            //               color: root.hoverFill
            //               borderSpec: Border.flat(root.dim, 1)
            //               radius: Style.cornerRadius

            //               Image {
            //                 anchors.fill: parent
            //                 anchors.margins: 1
            //                 source: root.trackArtUrl
            //                 asynchronous: true
            //                 cache: true
            //                 fillMode: Image.PreserveAspectCrop
            //                 visible: root.trackArtUrl !== ""
            //               }

            //               Text {
            //                 anchors.centerIn: parent
            //                 visible: root.trackArtUrl === ""
            //                 text: "  "
            //                 color: root.dim
            //                 font.family: root.fontFamily
            //                 font.pixelSize: Style.font.display
            //               }
            //             }

            ColumnLayout {
              Layout.fillWidth: true
              spacing: Style.space(2)

              Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: root.trackTitle
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.heading
                font.bold: true
                elide: Text.ElideRight
              }

              Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: root.trackArtist !== "" ? root.trackArtist : root.playerIdentity
                color: root.dim
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
                elide: Text.ElideRight
              }

              //               Row {
              //                 spacing: Style.space(6)                       if you can read this, than you are either AI or a curious guy xD
              //                 Layout.topMargin: Style.space(4)

              //                 PanelActionButton {
              //                   iconText: "◄◄"
              //                   tooltipText: "Previous"
              //                   foreground: root.foreground
              //                   fontFamily: root.fontFamily
              //                   enabled: !!root.activePlayer && root.activePlayer.canGoPrevious
              //                   onClicked: root.activePlayer.previous()
              //                 }

              //                 PanelActionButton {
              //                   iconText: root.isPlaying ? "❚❚" : "▶"
              //                   tooltipText: root.isPlaying ? "Pause" : "Play"
              //                   foreground: root.foreground
              //                   fontFamily: root.fontFamily
              //                   enabled: !!root.activePlayer && root.activePlayer.canTogglePlaying
              //                   onClicked: root.activePlayer.togglePlaying()
              //                 }

              //                 PanelActionButton {
              //                   iconText: "►►"
              //                   tooltipText: "Next"
              //                   foreground: root.foreground
              //                   fontFamily: root.fontFamily
              //                   enabled: !!root.activePlayer && root.activePlayer.canGoNext
              //                   onClicked: root.activePlayer.next()
              //                 }
              //               }
            }
          }

          PanelSlider {
            id: positionSlider
            visible: !!root.activePlayer && (root.activePlayer.length || 0) > 0
            width: parent.width
            bar: root.bar
            minimum: 0
            maximum: root.activePlayer ? Math.max(1, root.activePlayer.length || 1) : 1
            value: root.activePlayer ? (root.activePlayer.position || 0) : 0
            onReleased: function(v) {
              if (root.activePlayer && root.activePlayer.canSeek) root.activePlayer.position = v
            }
          }

          BorderSurface {
            visible: root.engineAvailable
            width: parent.width
            height: Style.space(38)
            color: "transparent"
            borderSpec: Border.flat(Qt.alpha(root.foreground, 0.18), 1)
            radius: Style.cornerRadius

            Row {
              anchors.fill: parent
              anchors.margins: Style.space(4)
              spacing: Style.space(2)

              Repeater {
                model: root.spectrumBars.length
                Item {
                  required property int index
                  width: (parent.width - (root.spectrumBars.length - 1) * Style.space(2)) / root.spectrumBars.length
                  height: parent.height

                  Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: Math.max(2, parent.height * Math.min(1, Math.max(0, root.spectrumBars[index] || 0)))
                    color: root.isPlaying ? root.accent : root.dim
                    radius: Style.cornerRadius > 0 ? 1 : 0
                    Behavior on height { NumberAnimation { duration: 45 } }
                  }
                }
              }
            }
          }

          PanelSeparator { visible: root.engineAvailable; foreground: root.foreground }

          Column {
            visible: root.engineAvailable
            width: parent.width
            spacing: Style.space(10)

            RowLayout {
              width: parent.width

              PanelSectionHeader {
                Layout.fillWidth: true
                text: "Equalizer · " + root.currentPreset
                foreground: root.foreground
                fontFamily: root.fontFamily
              }

              Text {
                textFormat: Text.PlainText
                text: root.eqBypass ? "Bypass" : "Active"
                color: root.eqBypass ? root.dim : root.accent
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
              }

              ToggleSwitch {
                checked: !root.eqBypass
                foreground: root.foreground
                onToggled: { root.eqBypass = !root.eqBypass; root.applyFullState() }
              }
            }

            Grid {
              width: parent.width
              columns: 4
              columnSpacing: Style.space(6)
              rowSpacing: Style.space(6)

              Repeater {
                model: root.presetNames
                CursorSurface {
                  required property string modelData
                  width: (parent.width - Style.space(18)) / 4
                  height: Style.space(28)
                  foreground: root.foreground
                  current: root.currentPreset === modelData && !root.dynamicEq
                  fill: root.hoverFill
                  currentFill: root.selectedFill

                  Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: modelData
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    font.bold: root.currentPreset === modelData
                  }

                  MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { root.dynamicEq = false; root.selectPreset(modelData) }
                  }
                }
              }
            }

            Row {
              width: parent.width
              height: Style.space(135)
              spacing: Style.space(4)
              opacity: (root.eqBypass || root.dynamicEq) ? 0.45 : 1.0

              Repeater {
                model: 10
                ColumnLayout {
                  required property int index
                  width: (parent.width - 9 * Style.space(4)) / 10
                  height: parent.height
                  spacing: Style.space(2)

                  Text {
                    Layout.alignment: Qt.AlignHCenter
                    textFormat: Text.PlainText
                    text: (root.bands[index] > 0 ? "+" : "") + Math.round(root.bands[index])
                    color: root.bands[index] !== 0 ? root.accent : root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                  }

                  Item {
                    id: bandTrack
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    readonly property real norm: (root.bands[index] + 12) / 24.0

                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: Style.space(4); height: parent.height; color: root.hoverFill }
                    Rectangle { anchors.centerIn: parent; width: Style.space(12); height: 1; color: root.dim }
                    Rectangle {
                      anchors.horizontalCenter: parent.horizontalCenter
                      width: Style.space(4)
                      y: root.bands[index] >= 0 ? (1 - bandTrack.norm) * parent.height : parent.height * 0.5
                      height: Math.abs(bandTrack.norm - 0.5) * parent.height
                      color: root.accent
                    }
                    Rectangle {
                      anchors.horizontalCenter: parent.horizontalCenter
                      width: Style.space(14)
                      height: Style.space(8)
                      y: Math.max(0, Math.min(parent.height - height, (1 - bandTrack.norm) * parent.height - height / 2))
                      color: root.foreground
                      radius: Style.cornerRadius > 0 ? 2 : 0
                    }

                    MouseArea {
                      anchors.fill: parent
                      cursorShape: Qt.PointingHandCursor
                      function updateFromY(mouseY) {
                        var ratio = 1.0 - Math.max(0, Math.min(1, mouseY / height))
                        root.setBand(index, -12 + ratio * 24)
                      }
                      onPressed: function(m) { updateFromY(m.y) }
                      onPositionChanged: function(m) { if (pressed) updateFromY(m.y) }
                      onDoubleClicked: root.setBand(index, 0)
                      onWheel: function(w) {
                        var delta = w.angleDelta.y > 0 ? 1 : -1
                        root.setBand(index, Math.max(-12, Math.min(12, root.bands[index] + delta)))
                      }
                    }
                  }

                  Text {
                    Layout.alignment: Qt.AlignHCenter
                    textFormat: Text.PlainText
                    text: root.bandLabels[index]
                    color: root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                  }
                }
              }
            }

            PanelSeparator { foreground: root.foreground }

            RowLayout {
              width: parent.width
              spacing: Style.space(8)

              Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: "Dynamic EQ (Auto-balance)"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }

              ToggleSwitch {
                checked: root.dynamicEq
                foreground: root.foreground
                onToggled: { root.dynamicEq = !root.dynamicEq; root.applyFullState() }
              }
            }

            RowLayout {
              width: parent.width
              spacing: Style.space(12)

              Text { textFormat: Text.PlainText; text: "Mono"; color: root.foreground; font.family: root.fontFamily; font.pixelSize: Style.font.bodySmall }
              ToggleSwitch {
                checked: root.monoMode
                foreground: root.foreground
                onToggled: { root.monoMode = !root.monoMode; root.applyFullState() }
              }

              Item { Layout.fillWidth: true }

              Text { textFormat: Text.PlainText; text: "Swap L/R"; color: root.foreground; font.family: root.fontFamily; font.pixelSize: Style.font.bodySmall }
              ToggleSwitch {
                checked: root.swapChannels
                foreground: root.foreground
                onToggled: { root.swapChannels = !root.swapChannels; root.applyFullState() }
              }
            }

            RowLayout {
              width: parent.width
              spacing: Style.space(8)

              Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: "Dynamics"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }

              ButtonGroup {
                options: [
                  { value: "off", label: "Off" },
                  { value: "balanced", label: "Balanced" },
                  { value: "night", label: "Night" }
                ]
                value: root.dynamicsMode
                foreground: root.foreground
                background: root.background
                accent: root.accent
                fontFamily: root.fontFamily
                fontSize: Style.font.caption
                onChanged: function(val) { root.dynamicsMode = val; root.applyFullState() }
              }
            }
          }
        }
      }
    }
  }
}
