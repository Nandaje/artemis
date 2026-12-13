import QtQuick 2.15
import QtQuick.Controls 2.2
import QtQuick.Layouts 1.3

import ComputerModel 1.0
import LibrarySearchModel 1.0

import ComputerManager 1.0
import StreamingPreferences 1.0
import SystemProperties 1.0
import SdlGamepadKeyNavigation 1.0

CenteredGridView {
    property string searchQuery
    property bool libraryPicker: false
    property ComputerModel computerModel : createModel()

    id: pcGrid
    focus: true
    activeFocusOnTab: true
    clip: true
    minMargin: 26
    horizontalMargin: minMargin
    topMargin: 22
    bottomMargin: 18
    cellWidth: availableWidth / Math.max(1, Math.min(3, Math.floor(availableWidth / 255)))
    cellHeight: 244
    objectName: libraryPicker ? qsTr("Library") : qsTr("Hosts")

    header: Label {
        height: 38
        width: pcGrid.availableWidth
        text: pcGrid.libraryPicker ? qsTr("Choose a PC to browse its apps") : qsTr("Your PCs")
        color: "#a1a5ae"
        font.pixelSize: 14
        verticalAlignment: Text.AlignVCenter
    }

    Component.onCompleted: {
        // Don't show any highlighted item until interacting with them.
        // We do this here instead of onActivated to avoid losing the user's
        // selection when backing out of a different page of the app.
        currentIndex = -1
    }

    // Note: Any initialization done here that is critical for streaming must
    // also be done in CliStartStreamSegue.qml, since this code does not run
    // for command-line initiated streams.
    StackView.onActivated: {
        // Setup signals on CM
        ComputerManager.computerAddCompleted.connect(addComplete)

        // Highlight the first item if a gamepad is connected
        if (currentIndex == -1 && SdlGamepadKeyNavigation.getConnectedGamepads() > 0) {
            currentIndex = 0
        }
    }

    StackView.onDeactivating: {
        ComputerManager.computerAddCompleted.disconnect(addComplete)
    }

    function pairingComplete(error)
    {
        console.log("PcView.pairingComplete called with error:", error)
        
        // Close both PIN dialogs
        pairDialog.close()
        otpProgressDialog.close()

        // Display a failed dialog if we got an error
        if (error !== undefined) {
            console.log("PcView: Showing error dialog:", error)
            errorDialog.text = error
            errorDialog.helpText = ""
            errorDialog.open()
        } else {
            console.log("PcView: Pairing successful, attempting navigation")
            
            // Successful pairing - navigate to AppView like Android does
            // Find the computer that was just paired (should now be paired)
            // Use OTP dialog's computer index if available, otherwise find first paired computer
            var targetIndex = otpPairDialog.computerIndex >= 0 ? otpPairDialog.computerIndex : -1
            
            console.log("PcView: Target index for navigation:", targetIndex)
            
            if (targetIndex >= 0) {
                console.log("PcView: Creating AppView for computer index:", targetIndex)
                
                // Navigate to the AppView for the newly paired computer
                var component = Qt.createComponent("AppView.qml")
                var appView = component.createObject(stackView, {
                    "showGames": pcGrid.libraryPicker,
                    "computerIndex": targetIndex, 
                    "objectName": computerModel.data(computerModel.index(targetIndex, 0), ComputerModel.NameRole) || "Computer"
                })
                stackView.push(appView)
                
                console.log("PcView: Navigation completed")
            } else {
                console.log("PcView: No valid target index, cannot navigate")
            }
        }
    }

    function addComplete(success, detectedPortBlocking)
    {
        if (!success) {
            errorDialog.text = qsTr("Unable to connect to the specified PC.")

            if (detectedPortBlocking) {
                errorDialog.text += "\n\n" + qsTr("This PC's Internet connection is blocking Moonlight. Streaming over the Internet may not work while connected to this network.")
            }
            else {
                errorDialog.helpText = qsTr("Click the Help button for possible solutions.")
            }

            errorDialog.open()
        }
    }

    function createModel()
    {
        var model = Qt.createQmlObject('import ComputerModel 1.0
import LibrarySearchModel 1.0; ComputerModel {}', parent, '')
        model.initialize(ComputerManager)
        model.pairingCompleted.connect(pairingComplete)
        model.connectionTestCompleted.connect(testConnectionDialog.connectionTestComplete)
        return model
    }

    Rectangle {
        x: 26
        y: 66
        width: pcGrid.availableWidth - 14
        height: 185
        radius: 12
        color: "#1a1b1e"
        border.color: "#2b2e33"
        visible: pcGrid.count === 0

        Column {
            anchors.centerIn: parent
            spacing: 10

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: pcGrid.searchQuery.trim() ? qsTr("No matching PCs") : qsTr("No PCs found")
                font.pixelSize: 17
                font.weight: Font.DemiBold
            }

            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !pcGrid.searchQuery.trim()
                text: StreamingPreferences.enableMdns ? qsTr("Looking for PCs on your local network.") :
                                                       qsTr("Automatic discovery is disabled.")
                color: "#a1a5ae"
            }

            AndromedaButton {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !pcGrid.searchQuery.trim()
                text: qsTr("+ Add PC")
                primary: true
                onClicked: addPcDialog.open()
            }
        }
    }

    model: LibrarySearchModel {
        id: hostSearch
        sourceModel: pcGrid.computerModel
        query: pcGrid.searchQuery
    }

    delegate: NavigableItemDelegate {
        id: hostCard
        width: pcGrid.cellWidth - 14
        height: pcGrid.cellHeight - 16
        grid: pcGrid
        hoverEnabled: true
        Accessible.name: model.name

        function hostRow() { return hostSearch.sourceRow(index) }

        property alias pcContextMenu: pcContextMenuLoader.item

        background: Rectangle {
            radius: 12
            color: "#1a1b1e"
            border.color: hostCard.highlighted || hostCard.hovered ? "#aebdce" : "#2b2e33"
        }

        Rectangle {
            id: hero
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 10
            height: 125
            radius: 9
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: !model.online ? "#24262a" : index % 2 ? "#f48538" : "#673bd3" }
                GradientStop { position: 1; color: !model.online ? "#24262a" : index % 2 ? "#d93e78" : "#3077e2" }
            }

            Image {
                anchors.centerIn: parent
                source: "qrc:/res/host-monitor.svg"
                width: 100
                height: 88
                sourceSize.width: 200
                sourceSize.height: 176
                opacity: model.online ? 0.94 : 0.45
            }

            Rectangle {
                x: 10
                y: 10
                width: statusRow.implicitWidth + 16
                height: 22
                radius: 11
                color: "#a015171a"

                Row {
                    id: statusRow
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6
                        height: 6
                        radius: 3
                        color: model.online ? "#49cf76" : "#878b94"
                    }
                    Label {
                        text: model.statusUnknown ? qsTr("Checking") : model.online ? qsTr("Online") : qsTr("Offline")
                        font.pixelSize: 11
                    }
                }
            }
        }

        Label {
            id: pcNameText
            anchors.top: hero.bottom
            anchors.topMargin: 9
            anchors.left: hero.left
            anchors.right: hero.right
            text: model.name
            font.pixelSize: 16
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Label {
            anchors.top: pcNameText.bottom
            anchors.left: hero.left
            anchors.right: hero.right
            text: model.paired ? qsTr("Paired") : qsTr("Pairing required")
            color: "#a1a5ae"
            font.pixelSize: 11
            elide: Text.ElideRight
        }

        AndromedaButton {
            anchors.left: hero.left
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            height: 33
            primary: model.online
            enabled: model.online || model.wakeable
            text: model.online ? (model.paired ? qsTr("Open apps") : qsTr("Pair PC")) : qsTr("Wake on LAN")
            onClicked: {
                if (model.online) {
                    hostCard.clicked()
                } else {
                    computerModel.wakeComputer(hostCard.hostRow())
                }
            }
        }

        AndromedaButton {
            anchors.right: hero.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            height: 33
            text: "⋮"
            Accessible.name: qsTr("PC options")
            onClicked: if (hostCard.pcContextMenu) hostCard.pcContextMenu.open()
        }

        Loader {
            id: pcContextMenuLoader
            asynchronous: true
            sourceComponent: NavigableMenu {
                id: pcContextMenu
                MenuItem {
                    text: qsTr("PC Status: %1").arg(model.online ? qsTr("Online") : qsTr("Offline"))
                    font.bold: true
                    enabled: false
                }
                NavigableMenuItem {
                    parentMenu: pcContextMenu
                    text: qsTr("View All Apps")
                    onTriggered: {
                        var component = Qt.createComponent("AppView.qml")
                        var appView = component.createObject(stackView, {"computerIndex": hostCard.hostRow(), "objectName": model.name, "showHiddenGames": true})
                        stackView.push(appView)
                    }
                    visible: model.online && model.paired
                }
                NavigableMenuItem {
                    parentMenu: pcContextMenu
                    text: qsTr("Wake PC")
                    onTriggered: computerModel.wakeComputer(hostCard.hostRow())
                    visible: !model.online && model.wakeable
                }
                NavigableMenuItem {
                    parentMenu: pcContextMenu
                    text: qsTr("Pair")
                    onTriggered: {
                        // Use standard pairing for GeForce Experience
                        var pin = computerModel.generatePinString()
                        computerModel.pairComputer(hostCard.hostRow(), pin)
                        pairDialog.pin = pin
                        pairDialog.open()
                    }
                    visible: model.online && !model.paired
                }
                NavigableMenuItem {
                    parentMenu: pcContextMenu
                    text: qsTr("Pair using OTP")
                    onTriggered: {
                        // Show OTP pairing dialog
                        otpPairDialog.computerIndex = hostCard.hostRow()
                        otpPairDialog.open()
                    }
                    visible: model.online && !model.paired
                }
                NavigableMenuItem {
                    parentMenu: pcContextMenu
                    text: qsTr("Test Network")
                    onTriggered: {
                        computerModel.testConnectionForComputer(hostCard.hostRow())
                        testConnectionDialog.open()
                    }
                }

                NavigableMenuItem {
                    parentMenu: pcContextMenu
                    text: qsTr("Rename PC")
                    onTriggered: {
                        renamePcDialog.pcIndex = hostCard.hostRow()
                        renamePcDialog.originalName = model.name
                        renamePcDialog.open()
                    }
                }
                NavigableMenuItem {
                    parentMenu: pcContextMenu
                    text: qsTr("Delete PC")
                    onTriggered: {
                        deletePcDialog.pcIndex = hostCard.hostRow()
                        deletePcDialog.pcName = model.name
                        deletePcDialog.open()
                    }
                }
                NavigableMenuItem {
                    parentMenu: pcContextMenu
                    text: qsTr("View Details")
                    onTriggered: {
                        showPcDetailsDialog.pcDetails = model.details
                        showPcDetailsDialog.open()
                    }
                }
            }
        }

        onClicked: {
            if (model.online) {
                if (!model.serverSupported) {
                    errorDialog.text = qsTr("The version of GeForce Experience on %1 is not supported by this build of Moonlight. You must update Moonlight to stream from %1.").arg(model.name)
                    errorDialog.helpText = ""
                    errorDialog.open()
                }
                else if (model.paired) {
                    // go to game view
                    var component = Qt.createComponent("AppView.qml")
                    var appView = component.createObject(stackView, {"computerIndex": hostCard.hostRow(), "objectName": model.name, "showGames": pcGrid.libraryPicker})
                    stackView.push(appView)
                }
                else {
                    // If we know this is an Apollo server, use OTP. Otherwise, use PIN.
                    if (model.apolloVersion) {
                        otpPairDialog.computerIndex = hostCard.hostRow()
                        otpPairDialog.open()
                    } else {
                        // Default to standard PIN pairing on click
                        var pin = computerModel.generatePinString()

                        // Kick off pairing in the background
                        computerModel.pairComputer(hostCard.hostRow(), pin)

                        // Display the pairing dialog
                        pairDialog.pin = pin
                        pairDialog.open()
                    }
                }
            } else if (!model.online) {
                // Using open() here because it may be activated by keyboard
                pcContextMenu.open()
            }
        }

        onPressAndHold: {
            // popup() ensures the menu appears under the mouse cursor
            if (pcContextMenu.popup) {
                pcContextMenu.popup()
            }
            else {
                // Qt 5.9 doesn't have popup()
                pcContextMenu.open()
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton;
            onClicked: {
                parent.pressAndHold()
            }
        }

        Keys.onMenuPressed: {
            // We must use open() here so the menu is positioned on
            // the ItemDelegate and not where the mouse cursor is
            pcContextMenu.open()
        }

        Keys.onDeletePressed: {
            deletePcDialog.pcIndex = hostCard.hostRow()
            deletePcDialog.pcName = model.name
            deletePcDialog.open()
        }
    }

    ErrorMessageDialog {
        id: errorDialog

        // Using Setup-Guide here instead of Troubleshooting because it's likely that users
        // will arrive here by forgetting to enable GameStream or not forwarding ports.
        helpUrl: "https://github.com/moonlight-stream/moonlight-docs/wiki/Setup-Guide"
    }

    NavigableMessageDialog {
        id: pairDialog

        // Pairing dialog must be modal to prevent double-clicks from triggering
        // pairing twice
        modal: true
        closePolicy: Popup.CloseOnEscape

        // don't allow edits to the rest of the window while open
        property string pin : "0000"
        text:qsTr("Please enter %1 on your host PC. This dialog will close when pairing is completed.").arg(pin)+"\n\n"+
             qsTr("If your host PC is running Sunshine, navigate to the Sunshine web UI to enter the PIN.")
        standardButtons: Dialog.Cancel
        onRejected: {
            // FIXME: We should interrupt pairing here
        }
    }

    NavigableMessageDialog {
        id: deletePcDialog
        // don't allow edits to the rest of the window while open
        property int pcIndex : -1
        property string pcName : ""
        text: qsTr("Are you sure you want to remove '%1'?").arg(pcName)
        standardButtons: Dialog.Yes | Dialog.No

        onAccepted: {
            computerModel.deleteComputer(pcIndex)
        }
    }

    NavigableMessageDialog {
        id: testConnectionDialog
        closePolicy: Popup.CloseOnEscape
        standardButtons: Dialog.Ok

        onAboutToShow: {
            testConnectionDialog.text = qsTr("Moonlight is testing your network connection to determine if any required ports are blocked.") + "\n\n" + qsTr("This may take a few seconds…")
            showSpinner = true
        }

        function connectionTestComplete(result, blockedPorts)
        {
            if (result === -1) {
                text = qsTr("The network test could not be performed because none of Moonlight's connection testing servers were reachable from this PC. Check your Internet connection or try again later.")
                imageSrc = "qrc:/res/baseline-warning-24px.svg"
            }
            else if (result === 0) {
                text = qsTr("This network does not appear to be blocking Moonlight. If you still have trouble connecting, check your PC's firewall settings.") + "\n\n" + qsTr("If you are trying to stream over the Internet, install the Moonlight Internet Hosting Tool on your gaming PC and run the included Internet Streaming Tester to check your gaming PC's Internet connection.")
                imageSrc = "qrc:/res/baseline-check_circle_outline-24px.svg"
            }
            else {
                text = qsTr("Your PC's current network connection seems to be blocking Moonlight. Streaming over the Internet may not work while connected to this network.") + "\n\n" + qsTr("The following network ports were blocked:") + "\n"
                text += blockedPorts
                imageSrc = "qrc:/res/baseline-error_outline-24px.svg"
            }

            // Stop showing the spinner and show the image instead
            showSpinner = false
        }
    }

    NavigableDialog {
        id: renamePcDialog
        property string label: qsTr("Enter the new name for this PC:")
        property string originalName
        property int pcIndex : -1;

        standardButtons: Dialog.Ok | Dialog.Cancel

        onOpened: {
            // Force keyboard focus on the textbox so keyboard navigation works
            editText.forceActiveFocus()
        }

        onClosed: {
            editText.clear()
        }

        onAccepted: {
            if (editText.text) {
                computerModel.renameComputer(pcIndex, editText.text)
            }
        }

        ColumnLayout {
            Label {
                text: renamePcDialog.label
                font.bold: true
            }

            TextField {
                id: editText
                placeholderText: renamePcDialog.originalName
                Layout.fillWidth: true
                focus: true

                Keys.onReturnPressed: {
                    renamePcDialog.accept()
                }

                Keys.onEnterPressed: {
                    renamePcDialog.accept()
                }
            }
        }
    }

    NavigableDialog {
        id: showPcDetailsDialog
        property string pcDetails : "";
        title: qsTr("Computer Details")
        standardButtons: Dialog.Ok
        
        // Make the dialog larger
        implicitWidth: 600
        implicitHeight: 500
        
            ScrollView {
            id: detailsScrollView
            anchors.fill: parent
            anchors.margins: 8  // Slightly larger margin for better appearance
            clip: true
            
            ScrollBar.vertical.policy: ScrollBar.AsNeeded
            ScrollBar.horizontal.policy: ScrollBar.AsNeeded
            
            // Ensure scrollbars stay within bounds
            ScrollBar.vertical.width: 12
            ScrollBar.horizontal.height: 12
            
            TextArea {
                id: detailsLabel
                text: showPcDetailsDialog.pcDetails
                wrapMode: Text.Wrap
                selectByMouse: true
                readOnly: true
                font.family: "SF Pro Display, Segoe UI, system-ui, Arial"
                font.pixelSize: 14  // Slightly larger for better readability
                font.weight: Font.Normal
                textFormat: Text.PlainText  // Use plain text to maintain transparent background
                
                // Use default text color for dark theme compatibility
                // Enhanced padding for better spacing
                padding: 20
                
                // Remove white border - use transparent background
                background: Rectangle {
                    color: "transparent"
                    border.width: 0
                }
                
                // Allow the text to expand naturally within the scroll area
                width: Math.max(detailsScrollView.availableWidth, implicitWidth)
                
                Keys.onReturnPressed: {
                    showPcDetailsDialog.accept()
                }

                Keys.onEnterPressed: {
                    showPcDetailsDialog.accept()
                }

                Keys.onEscapePressed: {
                    showPcDetailsDialog.reject()
                }
            }
        }
    }

    NavigableDialog {
        id: otpPairDialog
        property int computerIndex: -1
        property string computerName: computerIndex >= 0 ? (computerModel.data(computerModel.index(computerIndex, 0), ComputerModel.NameRole) || "") : ""
        
        title: qsTr("OTP Pairing")
        standardButtons: Dialog.Ok | Dialog.Cancel
        modal: true
        closePolicy: Popup.CloseOnEscape
        
        onOpened: {
            // Clear previous values and focus on PIN field
            pinField.text = ""
            passphraseField.text = ""
            pinField.forceActiveFocus()
        }
        
        onAccepted: {
            if (pinField.text.length === 4) {
                // Start OTP pairing
                computerModel.pairComputerWithOTP(computerIndex, pinField.text, passphraseField.text)
                
                // Show progress dialog
                otpProgressDialog.open()
            } else {
                // Show error for invalid PIN
                errorDialog.text = qsTr("PIN must be exactly 4 digits")
                errorDialog.helpText = ""
                errorDialog.open()
            }
        }
        
        ColumnLayout {
            width: parent.width
            spacing: 15
            
            Label {
                text: qsTr("Pairing with Apollo Server: %1").arg(otpPairDialog.computerName)
                font.bold: true
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
            
            Label {
                text: qsTr("Apollo servers use OTP (One-Time Password) pairing for enhanced security.")
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
            
            ColumnLayout {
                Layout.fillWidth: true
                
                Label {
                    text: qsTr("PIN (4 digits):")
                    font.bold: true
                }
                
                TextField {
                    id: pinField
                    placeholderText: qsTr("Enter 4-digit PIN")
                    Layout.fillWidth: true
                    maximumLength: 4
                    inputMethodHints: Qt.ImhDigitsOnly
                    
                    Keys.onReturnPressed: {
                        if (pinField.text.length === 4) {
                            passphraseField.forceActiveFocus()
                        }
                    }
                }
            }
            
            ColumnLayout {
                Layout.fillWidth: true
                
                Label {
                    text: qsTr("Passphrase (optional):")
                    font.bold: true
                }
                
                TextField {
                    id: passphraseField
                    placeholderText: qsTr("Enter passphrase (leave blank for default)")
                    Layout.fillWidth: true
                    
                    Keys.onReturnPressed: {
                        if (pinField.text.length === 4) {
                            otpPairDialog.accept()
                        }
                    }
                }
            }
            
            Label {
                text: qsTr("Enter the PIN from your Apollo server's web interface. Apollo generates this PIN for you.")
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: "gray"
                font.pointSize: 9
            }
        }
    }
    
    NavigableMessageDialog {
        id: otpProgressDialog
        title: qsTr("OTP Pairing in Progress")
        text: qsTr("Pairing with Apollo server...\n\nThis may take a few seconds.")
        standardButtons: Dialog.NoButton
        modal: true
        closePolicy: Popup.NoAutoClose
        showSpinner: true
        
        // The dialog will be closed automatically when pairing completes
        // via the pairingComplete() function
    }

    ScrollBar.vertical: ScrollBar {}
}
