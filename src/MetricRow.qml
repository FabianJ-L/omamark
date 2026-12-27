import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// One measured value, and how it compares with the other result.
ColumnLayout {
    id: row
    property string label
    property string unit
    property real value: 0
    property real spread: 0
    property real other: 0
    property real otherSpread: 0
    readonly property real change: other > 0 ? value / other - 1 : 0
    // The same rule as `omamark compare`: smaller than the noise is no difference.
    readonly property bool same: Math.abs(change) <= Math.max(spread, otherSpread, 0.03)
    spacing: 4

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Label {
            Layout.fillWidth: true
            text: row.label
            color: theme.muted
            font.pixelSize: 12
            elide: Text.ElideRight
        }
        Label {
            visible: row.spread > 0.1
            text: "±" + Math.round(row.spread * 50) + "%"
            color: theme.muted
            font.pixelSize: 11
            HoverHandler { id: shaky }
            ToolTip.visible: shaky.hovered
            ToolTip.text: qsTr("The runs differed a lot, so this value is unsteady")
        }
        Label {
            text: win.number(row.value) + " " + row.unit
            color: theme.text
            font.pixelSize: 13
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
        Label {
            visible: row.other > 0
            Layout.preferredWidth: 58
            horizontalAlignment: Text.AlignRight
            text: row.same ? "≈" : (row.change > 0 ? "▲ " : "▼ ") + win.percent(Math.abs(row.change))
            color: row.same ? theme.faint : row.change > 0 ? theme.accent : theme.text
            font.pixelSize: 12
            font.features: { "tnum": 1 }
        }
    }
    // The filled bar is this result, the tick is the other one.
    Item {
        visible: row.other > 0
        Layout.fillWidth: true
        implicitHeight: 6
        readonly property real most: Math.max(row.value, row.other)
        Rectangle { anchors.fill: parent; anchors.topMargin: 1; anchors.bottomMargin: 1; radius: Math.min(2, theme.radius); color: theme.grid }
        Rectangle {
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 1; bottomMargin: 1 }
            width: parent.width * row.value / parent.most
            radius: Math.min(2, theme.radius)
            color: theme.accent
            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        }
        Item {
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
            width: parent.width * row.other / parent.most
            Rectangle { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: 2; color: theme.text }
        }
    }
}
