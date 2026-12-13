import QtQuick 2.15
import QtQuick.Controls 2.2
import QtQuick.Controls.Material 2.2

import AppModel 1.0
import LibrarySearchModel 1.0
import ComputerManager 1.0
import SdlGamepadKeyNavigation 1.0

CenteredGridView {
    property string searchQuery
    property int computerIndex
    property AppModel appModel : createModel()
    property bool activated
    property bool showHiddenGames
    property bool showGames

    id: appGrid
    focus: true
    activeFocusOnTab: true
    clip: true
    minMargin: 26
    horizontalMargin: minMargin
    topMargin: 22
    bottomMargin: 18
    cellWidth: availableWidth / Math.max(1, Math.min(5, Math.floor(availableWidth / 175)))
    cellHeight: cellWidth + 32

    header: Label {
        width: appGrid.availableWidth
        height: 42
        text: qsTr("All apps (%1)").arg(appGrid.count)
        color: "#a1a5ae"
        font.pixelSize: 14
        verticalAlignment: Text.AlignVCenter
    }

    function computerLost()
    {
        // Go back to the PC view on PC loss
        stackView.pop()
    }

    Component.onCompleted: {
        // Don't show any highlighted item until interacting with them.
        // We do this here instead of onActivated to avoid losing the user's
        // selection when backing out of a different page of the app.
        currentIndex = -1
    }

    StackView.onActivated: {
        appModel.computerLost.connect(computerLost)
        activated = true

        // Highlight the first item if a gamepad is connected
        if (currentIndex == -1 && SdlGamepadKeyNavigation.getConnectedGamepads() > 0) {
            currentIndex = 0
        }

        if (!showGames && !showHiddenGames) {
            // Check if there's a direct launch app
            var directLaunchAppIndex = appSearch.visibleRow(appModel.getDirectLaunchAppIndex())
            if (directLaunchAppIndex >= 0) {
                // Start the direct launch app if nothing else is running
                currentIndex = directLaunchAppIndex
                currentItem.launchOrResumeSelectedApp(false)

                // Set showGames so we will not loop when the stream ends
                showGames = true
            }
        }
    }

    StackView.onDeactivating: {
        appModel.computerLost.disconnect(computerLost)
        activated = false
    }

    function createModel()
    {
        var model = Qt.createQmlObject('import AppModel 1.0
import LibrarySearchModel 1.0; AppModel {}', parent, '')
        model.initialize(ComputerManager, computerIndex, showHiddenGames)
        return model
    }

    model: LibrarySearchModel {
        id: appSearch
        sourceModel: appGrid.appModel
        query: appGrid.searchQuery
    }

    delegate: NavigableItemDelegate {
        id: libraryCard
        width: appGrid.cellWidth - 16
        height: appGrid.cellHeight - 12
        grid: appGrid
        hoverEnabled: true
        Accessible.name: model.name

        function appRow() { return appSearch.sourceRow(index) }

        property alias appContextMenu: appContextMenuLoader.item

        opacity: model.hidden ? 0.4 : 1.0
        background: Item {}

        Rectangle {
            id: artwork
            width: parent.width
            height: width
            radius: 10
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: ["#f78a36", "#2c7ddd", "#cf3a80", "#5d43cc", "#1b9da3"][index % 5] }
                GradientStop { position: 1; color: ["#d94076", "#1aadae", "#703dd6", "#3077e2", "#5052c5"][index % 5] }
            }

            Label {
                anchors.centerIn: parent
                visible: appIcon.isPlaceholder
                text: model.name.slice(0, 1).toUpperCase()
                color: "#63ffffff"
                font.pixelSize: artwork.width * 0.45
                font.weight: Font.Bold
            }

            Image {
                id: appIcon
                property bool isPlaceholder: status !== Image.Ready ||
                                             (!model.isAppCollectorGame &&
                                              ((sourceSize.width === 130 && sourceSize.height === 180) ||
                                               (sourceSize.width === 628 && sourceSize.height === 888) ||
                                               (sourceSize.width === 200 && sourceSize.height === 266)))
                anchors.fill: parent
                anchors.margins: 7
                source: model.boxart
                fillMode: Image.PreserveAspectFit
                visible: !isPlaceholder
            }

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: "transparent"
                border.width: 2
                border.color: libraryCard.highlighted || libraryCard.hovered ? "#f0f4ff" : "transparent"
            }
        }

        Label {
            id: appNameText
            anchors.top: artwork.bottom
            anchors.topMargin: 8
            width: parent.width
            text: model.name
            font.pixelSize: 14
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            ToolTip.text: text
            ToolTip.delay: 700
            ToolTip.visible: truncated && libraryCard.hovered
        }

        Loader {
            active: model.running
            asynchronous: true
            anchors.fill: artwork

            sourceComponent: Item {
                RoundButton {
                    anchors.horizontalCenterOffset: -32

                    anchors.centerIn: parent
                    implicitWidth: 52
                    implicitHeight: 52

                    Image {
                        source: "qrc:/res/play_arrow_FILL1_wght700_GRAD200_opsz48.svg"
                        anchors.centerIn: parent
                        sourceSize {
                            width: 38
                            height: 38
                        }
                    }

                    onClicked: {
                        launchOrResumeSelectedApp(true)
                    }

                    ToolTip.text: qsTr("Resume Game")
                    ToolTip.delay: 1000
                    ToolTip.timeout: 3000
                    ToolTip.visible: hovered

                    Material.background: "#D0808080"
                }

                RoundButton {
                    anchors.horizontalCenterOffset: 32

                    anchors.centerIn: parent
                    implicitWidth: 52
                    implicitHeight: 52

                    Image {
                        source: "qrc:/res/stop_FILL1_wght700_GRAD200_opsz48.svg"
                        anchors.centerIn: parent
                        sourceSize {
                            width: 38
                            height: 38
                        }
                    }

                    onClicked: {
                        doQuitGame()
                    }

                    ToolTip.text: qsTr("Quit Game")
                    ToolTip.delay: 1000
                    ToolTip.timeout: 3000
                    ToolTip.visible: hovered

                    Material.background: "#D0808080"
                }
            }
        }

        function launchOrResumeSelectedApp(quitExistingApp)
        {
            var runningId = appModel.getRunningAppId()
            if (runningId !== 0 && runningId !== model.appid) {
                if (quitExistingApp) {
                    quitAppDialog.appName = appModel.getRunningAppName()
                    quitAppDialog.segueToStream = true
                    quitAppDialog.nextAppName = model.name
                    quitAppDialog.nextAppIndex = libraryCard.appRow()
                    quitAppDialog.open()
                }

                return
            }

            var component = Qt.createComponent("StreamSegue.qml")
            var segue = component.createObject(stackView, {
                                                   "appName": model.name,
                                                   "session": appModel.createSessionForApp(libraryCard.appRow()),
                                                   "isResume": runningId === model.appid
                                               })
            stackView.push(segue)
        }

        onClicked: {
            // Only allow clicking on the box art for non-running games.
            // For running games, buttons will appear to resume or quit which
            // will handle starting the game and clicks on the box art will
            // be ignored.
            if (!model.running) {
                launchOrResumeSelectedApp(true)
            }
        }

        onPressAndHold: {
            // popup() ensures the menu appears under the mouse cursor
            if (appContextMenu.popup) {
                appContextMenu.popup()
            }
            else {
                // Qt 5.9 doesn't have popup()
                appContextMenu.open()
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton;
            onClicked: {
                parent.pressAndHold()
            }
        }

        Keys.onReturnPressed: {
            // Open the app context menu if activated via the gamepad or keyboard
            // for running games. If the game isn't running, the above onClicked
            // method will handle the launch.
            if (model.running) {
                // This will be keyboard/gamepad driven so use
                // open() instead of popup()
                appContextMenu.open()
            }
        }

        Keys.onEnterPressed: {
            // Open the app context menu if activated via the gamepad or keyboard
            // for running games. If the game isn't running, the above onClicked
            // method will handle the launch.
            if (model.running) {
                // This will be keyboard/gamepad driven so use
                // open() instead of popup()
                appContextMenu.open()
            }
        }

        Keys.onMenuPressed: {
            // This will be keyboard/gamepad driven so use open() instead of popup()
            appContextMenu.open()
        }

        function doQuitGame() {
            quitAppDialog.appName = appModel.getRunningAppName()
            quitAppDialog.segueToStream = false
            quitAppDialog.open()
        }

        Loader {
            id: appContextMenuLoader
            asynchronous: true
            sourceComponent: NavigableMenu {
                id: appContextMenu
                NavigableMenuItem {
                    parentMenu: appContextMenu
                    text: model.running ? qsTr("Resume Game") : qsTr("Launch Game")
                    onTriggered: launchOrResumeSelectedApp(true)
                }
                NavigableMenuItem {
                    parentMenu: appContextMenu
                    text: qsTr("Quit Game")
                    onTriggered: doQuitGame()
                    visible: model.running
                }
                NavigableMenuItem {
                    parentMenu: appContextMenu
                    checkable: true
                    checked: model.directLaunch
                    text: qsTr("Direct Launch")
                    onTriggered: appModel.setAppDirectLaunch(libraryCard.appRow(), !model.directLaunch)
                    enabled: !model.hidden

                    ToolTip.text: qsTr("Launch this app immediately when the host is selected, bypassing the app selection grid.")
                    ToolTip.delay: 1000
                    ToolTip.timeout: 3000
                    ToolTip.visible: hovered
                }
                NavigableMenuItem {
                    parentMenu: appContextMenu
                    checkable: true
                    checked: model.hidden
                    text: qsTr("Hide Game")
                    onTriggered: appModel.setAppHidden(libraryCard.appRow(), !model.hidden)
                    enabled: model.hidden || (!model.running && !model.directLaunch)

                    ToolTip.text: qsTr("Hide this game from the app grid. To access hidden games, right-click on the host and choose %1.").arg(qsTr("View All Apps"))
                    ToolTip.delay: 1000
                    ToolTip.timeout: 5000
                    ToolTip.visible: hovered
                }
            }
        }
    }

    Label {
        anchors.centerIn: parent
        width: Math.max(0, parent.width - 52)
        visible: appGrid.count === 0
        text: appGrid.searchQuery.trim() ? qsTr("No matching apps") :
                                          qsTr("This PC has no visible apps")
        color: "#a1a5ae"
        font.pixelSize: 16
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
    }

    NavigableMessageDialog {
        id: quitAppDialog
        property string appName : ""
        property bool segueToStream : false
        property string nextAppName: ""
        property int nextAppIndex: 0
        text:qsTr("Are you sure you want to quit %1? Any unsaved progress will be lost.").arg(appName)
        standardButtons: Dialog.Yes | Dialog.No

        function quitApp() {
            var component = Qt.createComponent("QuitSegue.qml")
            var params = {"appName": appName, "quitRunningAppFn": function() { appModel.quitRunningApp() }}
            if (segueToStream) {
                // Store the session and app name if we're going to stream after
                // successfully quitting the old app.
                params.nextAppName = nextAppName
                params.nextSession = appModel.createSessionForApp(nextAppIndex)
            }
            else {
                params.nextAppName = null
                params.nextSession = null
            }

            stackView.push(component.createObject(stackView, params))
        }

        onAccepted: quitApp()
    }

    ScrollBar.vertical: ScrollBar {}
}
