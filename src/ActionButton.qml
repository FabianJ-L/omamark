import QtQuick
import QtQuick.Controls

// A button in the theme's colors; `primary` fills it with the accent.
AbstractButton {
    id: control
    property bool primary: false
    property string hint: ""

    implicitHeight: 34
    implicitWidth: row.implicitWidth + 28
    opacity: enabled ? 1 : 0.45
    hoverEnabled: true

    background: Rectangle {
        radius: Math.min(6, theme.radius)
        color: control.primary ? Qt.alpha(theme.accent, control.hovered ? 0.88 : 1)
                               : Qt.alpha(theme.surfaceHover, control.hovered ? 1 : 0.6)
        border.width: control.primary ? 0 : 1
        border.color: control.visualFocus ? theme.accent : theme.border
    }
    contentItem: Item {
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8
            Label {
                text: control.text
                font.pixelSize: 13
                font.weight: control.primary ? Font.DemiBold : Font.Normal
                color: control.primary ? theme.accentForeground : theme.text
            }
            Label {
                visible: control.hint !== ""
                text: control.hint
                font.pixelSize: 11
                anchors.baseline: parent.children[0].baseline
                color: control.primary ? theme.accentForeground : theme.faint
                opacity: control.primary ? 0.65 : 1
            }
        }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
