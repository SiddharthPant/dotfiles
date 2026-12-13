import QtQuick

Rectangle {
    id: button
    required property string glyph
    required property bool selected
    signal clicked()
    height: 26
    width: 30
    anchors.verticalCenter: parent.verticalCenter
    radius: Theme.radiusSm
    color: hit.containsMouse ? Theme.surfaceHover : Theme.surface
    border.color: selected ? Theme.borderActive : Theme.border
    Text {
        anchors.centerIn: parent
        text: button.glyph
        color: button.selected ? Theme.text : Theme.textMuted
        font.family: Theme.fontFamily
        font.pixelSize: 17
    }
    MouseArea {
        id: hit
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
