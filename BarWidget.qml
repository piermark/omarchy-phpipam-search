import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A search icon in the bar; its panel searches phpIPAM as you type. The helper
// does the requests and the matching, and keeps the data for five minutes.
BarWidget {
  id: root
  moduleName: "community.phpipam-search"

  // open/close/opened is what `omarchy-shell shell toggle <id>` looks for.
  property bool opened: false
  readonly property string scriptPath: String(Qt.resolvedUrl("phpipam-search")).replace(/^file:\/\//, "")
  readonly property string connectPath: String(Qt.resolvedUrl("connect")).replace(/^file:\/\//, "")
  property string query: ""
  property var results: []
  property int total: 0
  property bool unregistered: false
  property bool stopped: false
  property string errorKind: ""
  property string errorDetail: ""
  property bool loaded: false
  property int selected: 0
  property string copied: ""
  property bool rerun: false
  property bool forceReload: false
  readonly property bool searching: query.trim().length >= 2

  function open() { opened = true }
  function close() { opened = false }
  function toggle() { opened = !opened }

  onOpenedChanged: {
    copied = ""
    if (!opened) return
    field.selectAll()
    // Also without a query: it loads the data, or says what is wrong.
    search()
  }

  function search() {
    debounce.stop()
    if (searchProc.running) { rerun = true; return }
    searchProc.command = ["/usr/bin/python3", "-I", scriptPath].concat(forceReload ? ["--refresh"] : [], ["--", query])
    forceReload = false
    root.stopped = false
    searchWatchdog.restart()
    searchProc.running = true
  }

  function reload() {
    forceReload = true
    search()
  }

  function show(raw) {
    var reply
    try { reply = JSON.parse(raw) } catch (e) { reply = { ok: false, error: "api", detail: "invalid helper response" } }
    errorKind = reply.ok ? "" : String(reply.error || "api")
    errorDetail = String(reply.detail || "")
    results = reply.results || []
    total = reply.total || 0
    unregistered = reply.unregistered === true
    selected = 0
    flick.contentY = 0
    loaded = true
  }

  function errorText() {
    var known = ["config", "appid", "code", "network", "stopped"].indexOf(errorKind) >= 0 ? errorKind : "api"
    var message = strings.t("error." + known)
    return message.indexOf("%1") >= 0 ? message.arg(errorDetail) : message
  }

  function copy(value) {
    if (!value) return
    Quickshell.execDetached(["wl-copy", "--", value])
    copied = value
    copiedTimer.restart()
  }

  function openPage(url) {
    if (!/^https?:\/\//.test(url)) return
    Quickshell.execDetached(["xdg-open", url])
    close()
  }

  // In a terminal, through the plugin's connect script.
  function connect(protocol, row) {
    if (!row || row.type !== "address" || !/^[0-9a-f][0-9a-f.:]+$/i.test(row.ip)) return
    Quickshell.execDetached(["omarchy-launch-tui", "--app-id=org.omarchy.phpipam-connect",
      "--title=" + protocol + " " + row.ip, "bash", root.connectPath, protocol, row.ip])
    close()
  }

  function move(step) {
    if (results.length === 0) return
    selected = Math.max(0, Math.min(results.length - 1, selected + step))
    Qt.callLater(function() {
      var row = rowRepeater.itemAt(root.selected)
      if (!row) return
      var top = Math.min(flick.contentY, row.y)
      flick.contentY = Math.max(0, Math.max(top, Math.min(row.y, row.y + row.height - flick.height)))
    })
  }

  function fieldValue(field) {
    if (field.key !== "lastSeen") return field.value
    var m = /^(\d+)-(\d+)-(\d+) (\d+):(\d+)/.exec(field.value)
    if (!m) return field.value
    return new Date(m[1], m[2] - 1, m[3], m[4], m[5]).toLocaleString(Qt.locale(Commons.I18n.formatLocale), Locale.ShortFormat)
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // Watchdog: a helper that never exits is stopped, so later searches are not stuck behind it.
  Timer {
    id: searchWatchdog
    interval: 300000
    onTriggered: if (searchProc.running) { root.stopped = true; searchProc.running = false }
  }

  Process {
    id: searchProc
    stdout: StdioCollector {
      waitForEnd: true
      // A reply to an older query is dropped: the newer search follows it.
      onStreamFinished: {
        searchWatchdog.stop()
        if (root.stopped) { root.stopped = false; if (!root.rerun) root.show('{"ok": false, "error": "stopped"}'); return }
        if (!root.rerun) root.show(text)
      }
    }
    onRunningChanged: if (!running && root.rerun) { root.rerun = false; root.search() }
  }

  Timer { id: debounce; interval: 180; onTriggered: root.search() }
  Timer { id: copiedTimer; interval: 2500; onTriggered: root.copied = "" }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰩠"
    tooltipText: strings.t("tooltip")
    onPressed: root.toggle()
  }

  component PlainText: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.caption
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: field
    contentWidth: panel.fittedContentWidth(Style.space(500))
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      Row {
        width: parent.width
        spacing: Style.space(8)

        TextField {
          id: field
          width: parent.width - reloadButton.width - parent.spacing
          foreground: Commons.Color.popups.text
          placeholderText: strings.t("placeholder")
          maximumLength: 200
          selectByMouse: true
          onTextChanged: { root.query = text; debounce.restart() }
          Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) root.close()
            else if (event.key === Qt.Key_Down) root.move(1)
            else if (event.key === Qt.Key_Up) root.move(-1)
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
              || ((event.key === Qt.Key_S || event.key === Qt.Key_T) && event.modifiers === Qt.ControlModifier)) {
              event.accepted = true
              var row = root.results[root.selected]
              // Not while the list still belongs to what was typed before.
              if (!row || debounce.running || searchProc.running) return
              if (event.key === Qt.Key_S) root.connect("ssh", row)
              else if (event.key === Qt.Key_T) root.connect("telnet", row)
              else if (event.modifiers & Qt.ControlModifier) root.openPage(row.url)
              else root.copy(row.ip)
            } else return
            event.accepted = true
          }
        }

        PanelActionButton {
          id: reloadButton
          anchors.verticalCenter: parent.verticalCenter
          iconText: "󰑐"
          foreground: Commons.Color.popups.text
          tooltipText: strings.t("refresh")
          onClicked: { root.reload(); field.forceActiveFocus() }
        }
      }

      PlainText {
        width: parent.width
        wrapMode: Text.WordWrap
        opacity: root.errorKind ? 1 : 0.65
        color: root.errorKind ? Commons.Color.urgent : Commons.Color.popups.text
        visible: text !== ""
        text: root.copied ? strings.t("copied").arg(root.copied)
          : root.errorKind ? root.errorText()
          : !root.loaded ? strings.t("loading")
          : !root.searching ? strings.t("hint")
          : root.unregistered ? strings.t("unregistered")
          : root.results.length === 0 ? (searchProc.running || debounce.running ? strings.t("loading") : strings.t("empty"))
          : root.total > root.results.length
            ? strings.tn("more", root.results.length).arg(Commons.I18n.formatNumber(root.results.length)).arg(Commons.I18n.formatNumber(root.total))
          : ""
      }

      Flickable {
        id: flick
        width: parent.width
        height: Math.min(rows.implicitHeight, Style.space(460), panel.availableCardHeight * 0.7)
        visible: root.results.length > 0
        contentWidth: width
        contentHeight: rows.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        WheelScroll { flickable: flick }

        Column {
          id: rows
          width: flick.width
          spacing: Style.space(2)

          Repeater {
            id: rowRepeater
            model: root.results

            Rectangle {
              id: row
              required property var modelData
              required property int index
              readonly property bool current: index === root.selected
              width: rows.width
              height: rowColumn.implicitHeight + Style.space(12)
              radius: Style.cornerRadius
              color: current ? Style.hoverFill : rowMouse.containsMouse ? Style.normalFill : "transparent"

              MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { root.selected = row.index; field.forceActiveFocus() }
              }

              Column {
                id: rowColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(4)

                Item {
                  width: parent.width
                  height: Math.max(titleText.implicitHeight, actions.visible ? actions.height : 0)

                  PlainText {
                    id: titleText
                    anchors.left: parent.left
                    anchors.right: ipText.left
                    anchors.rightMargin: Style.space(8)
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.title
                    font.pixelSize: Style.font.body
                    font.bold: row.current
                    elide: Text.ElideRight
                  }
                  PlainText {
                    id: ipText
                    anchors.right: actions.visible ? actions.left : parent.right
                    anchors.rightMargin: actions.visible ? Style.space(8) : 0
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.ip === row.modelData.title ? "" : row.modelData.ip
                    font.pixelSize: Style.font.body
                    opacity: row.current ? 1 : 0.65
                  }
                  Row {
                    id: actions
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.current
                    PanelActionButton {
                      visible: row.modelData.type === "address"
                      iconText: "󰣀"
                      foreground: Commons.Color.popups.text
                      tooltipText: strings.t("ssh")
                      onClicked: root.connect("ssh", row.modelData)
                    }
                    PanelActionButton {
                      visible: row.modelData.type === "address"
                      iconText: "󰆍"
                      foreground: Commons.Color.popups.text
                      tooltipText: strings.t("telnet")
                      onClicked: root.connect("telnet", row.modelData)
                    }
                    PanelActionButton {
                      iconText: "󰆏"
                      foreground: Commons.Color.popups.text
                      tooltipText: strings.t("copy")
                      onClicked: root.copy(row.modelData.ip)
                    }
                    PanelActionButton {
                      iconText: "󰏌"
                      foreground: Commons.Color.popups.text
                      tooltipText: strings.t("open")
                      onClicked: root.openPage(row.modelData.url)
                    }
                  }
                }

                Repeater {
                  model: row.current ? row.modelData.fields : []

                  Row {
                    id: fieldRow
                    required property var modelData
                    width: rowColumn.width
                    spacing: Style.space(8)
                    PlainText {
                      width: Style.space(130)
                      text: fieldRow.modelData.key ? strings.t("field." + fieldRow.modelData.key) : fieldRow.modelData.label
                      opacity: 0.65
                      elide: Text.ElideRight
                    }
                    PlainText {
                      width: parent.width - Style.space(130) - parent.spacing
                      text: root.fieldValue(fieldRow.modelData)
                      wrapMode: Text.Wrap
                      maximumLineCount: 4
                      elide: Text.ElideRight
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
