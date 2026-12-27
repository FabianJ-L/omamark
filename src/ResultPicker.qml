import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material

// Picks one saved result, by its date and PC.
ComboBox {
    id: control
    font.pixelSize: 13
    implicitHeight: 34
    Material.background: theme.surfaceHover
    Material.foreground: theme.text
    background: Rectangle {
        radius: Math.min(6, theme.radius)
        color: Qt.alpha(theme.surfaceHover, control.hovered ? 1 : 0.6)
        border.color: control.visualFocus || control.popup.visible ? theme.accent : theme.border
    }
    contentItem: Label {
        leftPadding: 12
        rightPadding: 4
        text: control.displayText
        font: control.font
        color: theme.text
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
}
