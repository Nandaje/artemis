import QtQuick 2.9
import QtQuick.Controls 2.15

Button {
    id: control
    property bool primary: false
    property bool selected: false
    property bool quiet: false

    topInset: 0
    bottomInset: 0

    hoverEnabled: true
    implicitHeight: 38
    implicitWidth: Math.max(38, contentItem.implicitWidth + 24)
    font.pixelSize: 13
    icon.width: 20
    icon.height: 20
    icon.color: selected ? "#5aaaff" : "#e4e7ed"

    background: Rectangle {
        radius: 9
        color: control.primary ? (control.down ? "#2369c2" : "#2e7bdd") :
               control.selected ? "#172a43" :
               control.hovered || control.down || (!control.quiet && control.text.length) ? "#24262a" : "transparent"
        border.width: control.visualFocus ? 1 : 0
        border.color: "#9acbff"
    }

    ToolTip.delay: 600
    ToolTip.visible: hovered && ToolTip.text.length > 0
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
}
