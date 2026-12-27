import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// One thing a PC can be good at: whether to measure it, and how it did.
Card {
    id: card
    required property var modelData
    required property int index
    readonly property string key: modelData.key
    readonly property var info: win.result && win.result.profiles[key] ? win.result.profiles[key] : null
    readonly property bool missing: modelData.missing !== null
    readonly property bool downloadable: modelData.download > 0
    readonly property bool selected: win.selected.indexOf(key) >= 0
    readonly property var metrics: win.result ? (backend.status.metrics || []).filter(
        m => m.profile === key && win.result.metrics[m.key]) : []

    implicitHeight: column.implicitHeight + 36
    border.color: selected ? Qt.alpha(theme.accent, 0.7) : theme.border

    ColumnLayout {
        id: column
        x: 18
        y: 18
        width: parent.width - 36
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Rectangle {
                implicitWidth: 18
                implicitHeight: 18
                radius: Math.min(4, theme.radius)
                color: card.selected ? theme.accent : "transparent"
                border.color: card.selected ? theme.accent : theme.faint
                opacity: card.missing ? 0.4 : 1
                Label { anchors.centerIn: parent; visible: card.selected; text: "✓"; font.pixelSize: 12; font.bold: true; color: theme.accentForeground }
            }
            Label {
                Layout.fillWidth: true
                text: card.modelData.title
                color: theme.text
                font.pixelSize: 14
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
            }
            Label { text: card.index + 1; color: theme.muted; font.pixelSize: 11 }
            HoverHandler { cursorShape: card.missing ? Qt.ArrowCursor : Qt.PointingHandCursor }
            TapHandler { onTapped: win.toggle(card.index) }
        }

        // Points only say something once there is a reference PC.
        RowLayout {
            visible: card.info !== null && card.info.score !== null
            spacing: 8
            Label {
                text: card.info && card.info.score !== null ? Math.round(card.info.score) : ""
                color: theme.text
                font.pixelSize: 34
                font.weight: Font.Bold
            }
            Label {
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: 7
                text: qsTr("points")
                color: theme.muted
                font.pixelSize: 12
            }
        }
        Label {
            visible: card.info !== null && !!card.info.device
            Layout.fillWidth: true
            text: card.info && card.info.device ? card.info.device : ""
            color: theme.accent
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Repeater {
            model: card.metrics
            MetricRow {
                required property var modelData
                readonly property var mine: win.result ? win.result.metrics[modelData.key] : undefined
                readonly property var theirs: win.baseline ? win.baseline.metrics[modelData.key] : undefined
                Layout.fillWidth: true
                label: modelData.label
                unit: modelData.unit
                value: mine ? mine.value : 0
                spread: mine ? mine.spread : 0
                other: theirs ? theirs.value : 0
                otherSpread: theirs ? theirs.spread : 0
            }
        }

        // Speed over the minutes of full load.
        Item {
            id: curve
            readonly property var points: card.info && card.info.curve ? card.info.curve : []
            readonly property real most: points.length ? Math.max.apply(null, points) : 1
            visible: points.length > 2
            Layout.fillWidth: true
            implicitHeight: 48
            Row {
                anchors.fill: parent
                Repeater {
                    model: curve.points
                    Item {
                        required property real modelData
                        width: curve.width / curve.points.length
                        height: curve.height
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: Math.max(1, parent.width - 1)
                            height: parent.height * parent.modelData / curve.most
                            color: Qt.alpha(theme.accent, 0.7)
                        }
                    }
                }
            }
        }

        Repeater {
            model: card.info ? card.info.notes.concat(card.info.skipped.map(s => "– " + s)) : []
            Label {
                required property string modelData
                Layout.fillWidth: true
                text: modelData
                color: theme.muted
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }

        Label {
            visible: card.info === null
            Layout.fillWidth: true
            text: card.missing ? qsTr("Needs: %1").arg(card.modelData.missing) : qsTr("Not measured in this result")
            color: theme.muted
            font.pixelSize: 12
            wrapMode: Text.Wrap
        }
        ActionButton {
            visible: card.missing && card.downloadable
            enabled: !backend.busy
            text: qsTr("Download (about %1 GB)").arg(Number(card.modelData.download).toLocaleString(Qt.locale(), 'f', card.modelData.download % 1 ? 1 : 0))
            onClicked: backend.setup(card.key)
        }
    }
}
