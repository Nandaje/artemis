import QtQuick 2.9
import QtQuick.Controls 2.2

GroupBox {
    id: card
    padding: 22
    topPadding: 56

    label: Label {
        x: 22
        y: 19
        text: card.title
        font.pixelSize: 17
        font.weight: Font.DemiBold
    }

    background: Rectangle {
        color: "#1a1b1e"
        radius: 12
        border.color: "#2b2e33"
    }
}
