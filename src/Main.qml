import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1160
    height: 860
    minimumWidth: 640
    minimumHeight: 520
    visible: true
    title: "Omamark"
    // See-through like the terminal, so Hyprland's blur shows behind it.
    color: Qt.alpha(theme.background, 0.72)

    Material.theme: theme.background.hslLightness > 0.5 ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.surfaceHover
    Material.foreground: theme.text

    property bool helpVisible: false
    readonly property int gap: 14
    readonly property var profiles: backend.status.profiles || []
    readonly property var results: backend.status.results || []
    readonly property var problems: backend.status.problems || []
    readonly property bool ready: backend.status.version !== undefined

    // Which profiles the next run measures. Filled once the script has said
    // what this PC can run.
    property var selected: []
    property bool selectedOnce: false
    property string resultId: ""
    property string baselineId: ""
    // The result to show as soon as the script lists it.
    property string wantedId: ""

    readonly property int resultIndex: Math.max(0, results.findIndex(r => r.id === resultId))
    readonly property var result: results.length ? results[resultIndex] : null
    readonly property var others: [{ id: "", text: qsTr("Nothing") }]
        .concat(backend.status.reference ? [{ id: "reference", text: qsTr("Reference PC: %1").arg(shortModel(backend.status.reference)) }] : [])
        .concat(results.filter(r => result && r.id !== result.id && r.comparable && result.comparable).map(r => ({ id: r.id, text: describe(r) })))
    readonly property var baseline: baselineId === "reference" ? backend.status.reference
        : (result && baselineId !== result.id && results.find(r => r.id === baselineId)) || null

    function number(value) {
        translator.language
        return Number(value).toLocaleString(Qt.locale(), 'f', value < 100 ? 1 : 0)
    }
    function percent(value) {
        return Number(value * 100).toLocaleString(Qt.locale(), 'f', 0) + "%"
    }
    // "ROG Zephyrus G14 GA403UV_GA403UV" and the like: the maker and the code say little here.
    function shortModel(r) {
        const words = r.model.split(" ").filter(w => !/_/.test(w) && !/^(ASUSTeK|COMPUTER|INC\.?|Inc\.?|Ltd\.?|Corporation)$/.test(w))
        return words.join(" ") || r.cpu
    }
    function describe(r) {
        translator.language
        return new Date(r.date).toLocaleString(Qt.locale(), Locale.ShortFormat) + " · " + shortModel(r) + (r.problems.length ? "  !" : "")
    }
    function toggle(index) {
        const p = profiles[index]
        if (!p || p.missing !== null || backend.busy)
            return
        selected = selected.indexOf(p.key) >= 0 ? selected.filter(k => k !== p.key) : selected.concat([p.key])
    }
    function browse(delta) {
        const next = resultIndex + delta
        if (next >= 0 && next < results.length)
            resultId = results[next].id
    }
    function cycleBaseline() {
        const at = others.findIndex(o => o.id === baselineId)
        baselineId = others[(at + 1) % others.length].id
    }

    Connections {
        target: backend
        function onSaved(id) { win.wantedId = id }
        function onStatusChanged() {
            if (!win.selectedOnce) {
                win.selected = win.profiles.filter(p => p.missing === null && !p.onRequest).map(p => p.key)
                win.selectedOnce = true
            }
            if (win.wantedId !== "" && win.results.some(r => r.id === win.wantedId)) {
                win.resultId = win.wantedId
                win.wantedId = ""
            }
        }
    }
    // Plugging in the charger or installing a tool happens outside the window.
    onActiveChanged: if (active && ready) backend.refresh()

    Shortcut { sequence: "?"; onActivated: win.helpVisible = !win.helpVisible }
    Shortcut { sequence: "Esc"; enabled: win.helpVisible || backend.busy; onActivated: win.helpVisible ? win.helpVisible = false : backend.cancel() }
    Shortcut { sequence: "Q"; onActivated: win.close() }
    Shortcut { sequence: "Space"; enabled: !backend.busy && !win.helpVisible; onActivated: backend.run(win.selected) }
    Shortcut { sequence: "Left"; onActivated: win.browse(1) }
    Shortcut { sequence: "Right"; onActivated: win.browse(-1) }
    Shortcut { sequence: "C"; onActivated: win.cycleBaseline() }
    Shortcut { sequence: "O"; onActivated: backend.openFolder() }
    Shortcut { sequence: "1"; onActivated: win.toggle(0) }
    Shortcut { sequence: "2"; onActivated: win.toggle(1) }
    Shortcut { sequence: "3"; onActivated: win.toggle(2) }
    Shortcut { sequence: "4"; onActivated: win.toggle(3) }
    Shortcut { sequence: "5"; onActivated: win.toggle(4) }
    Shortcut { sequence: "6"; onActivated: win.toggle(5) }
    Shortcut { sequence: "7"; onActivated: win.toggle(6) }

    // Right-to-left languages mirror the window; the Translator sets the
    // application's layout direction.
    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: win.gap

            // ── Name, this PC, and the button that measures ──
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Label { text: "Omamark"; font.pixelSize: 18; font.weight: Font.DemiBold; color: theme.text }
                    Label {
                        Layout.fillWidth: true
                        text: win.ready ? [backend.status.machine.cpu].concat(backend.status.machine.gpus.map(g => g.name),
                                          [win.number(backend.status.machine.ram_gb) + " GB RAM"]).join(" · ") : qsTr("Looking at this PC…")
                        color: theme.muted
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
                ActionButton {
                    visible: !backend.busy
                    primary: true
                    enabled: win.ready && win.selected.length > 0
                    text: win.problems.length ? qsTr("Measure anyway") : qsTr("Measure")
                    hint: qsTr("Space")
                    onClicked: backend.run(win.selected)
                }
                ActionButton {
                    visible: backend.busy
                    text: qsTr("Stop")
                    hint: "Esc"
                    onClicked: backend.cancel()
                }
                ActionButton { text: "?"; onClicked: win.helpVisible = true }
            }

            // ── What is running ──
            Card {
                visible: backend.busy
                Layout.fillWidth: true
                implicitHeight: progress.implicitHeight + 28
                ColumnLayout {
                    id: progress
                    x: 18
                    y: 14
                    width: parent.width - 36
                    spacing: 10
                    Label {
                        Layout.fillWidth: true
                        text: (backend.job === "setup" ? qsTr("Downloading: %1").arg(backend.profile) : backend.profile)
                              + (backend.step ? " · " + backend.step : "")
                        color: theme.text
                        font.pixelSize: 13
                        elide: Text.ElideRight
                    }
                    ProgressBar {
                        Layout.fillWidth: true
                        indeterminate: backend.percent < 0
                        value: Math.max(0, backend.percent) / 100
                    }
                    Label {
                        visible: backend.job === "run"
                        text: qsTr("Please leave the PC alone until it is done.")
                        color: theme.muted
                        font.pixelSize: 11
                    }
                }
            }

            // ── What would distort the results, and what went wrong ──
            Card {
                visible: !backend.busy && (win.problems.length > 0 || backend.error !== "")
                Layout.fillWidth: true
                implicitHeight: warnings.implicitHeight + 28
                border.color: theme.accent
                ColumnLayout {
                    id: warnings
                    x: 18
                    y: 14
                    width: parent.width - 36
                    spacing: 5
                    Label {
                        visible: backend.error !== ""
                        Layout.fillWidth: true
                        text: backend.error
                        color: theme.text
                        font.pixelSize: 13
                        wrapMode: Text.Wrap
                    }
                    Label {
                        visible: win.problems.length > 0
                        text: qsTr("Measuring now would give lower numbers:")
                        color: theme.text
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    Repeater {
                        model: win.problems
                        Label { required property string modelData; Layout.fillWidth: true; text: modelData; color: theme.muted; font.pixelSize: 12; wrapMode: Text.Wrap }
                    }
                }
            }

            // ── Which result, against which ──
            RowLayout {
                visible: win.results.length > 0
                Layout.fillWidth: true
                spacing: 10
                Label { text: qsTr("Result"); color: theme.muted; font.pixelSize: 12 }
                ResultPicker {
                    Layout.fillWidth: true
                    model: win.results.map(r => win.describe(r))
                    currentIndex: win.resultIndex
                    onActivated: index => win.resultId = win.results[index].id
                }
                Label { text: qsTr("Compare with"); color: theme.muted; font.pixelSize: 12 }
                ResultPicker {
                    Layout.fillWidth: true
                    model: win.others.map(o => o.text)
                    currentIndex: Math.max(0, win.others.findIndex(o => o.id === win.baselineId))
                    onActivated: index => win.baselineId = win.others[index].id
                }
            }
            Label {
                visible: win.result !== null && (win.result.problems.length > 0 || !win.result.comparable)
                Layout.fillWidth: true
                text: !win.result ? "" : !win.result.comparable ? qsTr("Measured with another version of the tests, so it can't be compared.")
                                       : qsTr("Not a fair measurement: %1").arg(win.result.problems.join(" "))
                color: theme.muted
                font.pixelSize: 12
                wrapMode: Text.Wrap
            }

            // ── The profiles ──
            Flickable {
                id: flick
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: columns.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: flick.contentHeight > flick.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff }

                // Columns rather than a grid, so a short card leaves no hole below it.
                RowLayout {
                    id: columns
                    readonly property int count: width > 980 ? 3 : width > 620 ? 2 : 1
                    width: flick.width
                    spacing: win.gap
                    Repeater {
                        model: columns.count
                        ColumnLayout {
                            id: stack
                            required property int index
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                            spacing: win.gap
                            Repeater {
                                model: win.profiles
                                ProfileCard {
                                    visible: index % columns.count === stack.index
                                    Layout.fillWidth: true
                                }
                            }
                        }
                    }
                }
            }
            Label {
                visible: win.ready
                Layout.fillWidth: true
                text: qsTr("Drop result files from other PCs here to compare them.")
                color: theme.muted
                font.pixelSize: 11
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
            }
        }

        DropArea {
            id: drop
            anchors.fill: parent
            keys: ["text/uri-list"]
            enabled: !backend.busy
            onDropped: event => { backend.importFiles(event.urls); event.accept() }
            Rectangle {
                anchors.fill: parent
                visible: drop.containsDrag
                color: Qt.alpha(theme.accent, 0.12)
                border.color: theme.accent
                border.width: 2
                radius: theme.radius
            }
        }
        HelpOverlay {
            anchors.fill: parent
            shown: win.helpVisible
            onDismissed: win.helpVisible = false
        }
    }
}
