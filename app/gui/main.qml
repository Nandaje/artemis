import QtQuick 2.15
import QtQuick.Controls 2.2
import QtQuick.Layouts 1.3
import QtQuick.Window 2.2
import QtQuick.Controls.Material 2.2

import ComputerManager 1.0
import AutoUpdateChecker 1.0
import StreamingPreferences 1.0
import SystemProperties 1.0
import SdlGamepadKeyNavigation 1.0

ApplicationWindow {
    property bool pollingActive: false

    // Set by SettingsView to force the back operation to pop all
    // pages except the initial view. This is required when doing
    // a retranslate() because AppView breaks for some reason.
    property bool clearOnBack: false

    id: window
    width: 1280
    height: 740
    minimumWidth: 580
    minimumHeight: 420
    color: "#101113"

    readonly property bool isDesktopShell: initialView === "qrc:/gui/PcView.qml"
    readonly property var page: stackView.currentItem
    readonly property bool inHosts: !!page && qmltypeof(page, "PcView") && !page.libraryPicker
    readonly property bool inLibrary: !!page && (qmltypeof(page, "AppView") ||
                                              (qmltypeof(page, "PcView") && page.libraryPicker))
    readonly property bool inSettings: !!page && qmltypeof(page, "SettingsView")

    Material.theme: Material.Dark
    Material.accent: "#398df0"
    Material.background: "#191b1e"
    Material.foreground: "#f0f2f5"

    function showLibrary() {
        var library = stackView.find(function(item) { return qmltypeof(item, "AppView") })
        if (library) {
            stackView.pop(library)
        } else if (!inLibrary) {
            stackView.pop(null, StackView.Immediate)
            stackView.push("qrc:/gui/PcView.qml", { libraryPicker: true })
        }
    }

    // This function runs prior to creation of the initial StackView item
    function doEarlyInit() {
        SdlGamepadKeyNavigation.enable()
    }

    Component.onCompleted: {
        // Show the window according to the user's preferences
        if (SystemProperties.hasDesktopEnvironment) {
            if (StreamingPreferences.uiDisplayMode == StreamingPreferences.UI_MAXIMIZED) {
                window.showMaximized()
            }
            else if (StreamingPreferences.uiDisplayMode == StreamingPreferences.UI_FULLSCREEN) {
                window.showFullScreen()
            }
            else {
                window.show()
            }
        } else {
            window.showFullScreen()
        }

        // Display any modal dialogs for configuration warnings
        if (SystemProperties.isWow64) {
            wow64Dialog.open()
        }
        else if (!SystemProperties.hasHardwareAcceleration && StreamingPreferences.videoDecoderSelection !== StreamingPreferences.VDS_FORCE_SOFTWARE) {
            if (SystemProperties.isRunningXWayland) {
                xWaylandDialog.open()
            }
            else {
                noHwDecoderDialog.open()
            }
        }

        if (SystemProperties.unmappedGamepads) {
            unmappedGamepadDialog.unmappedGamepads = SystemProperties.unmappedGamepads
            unmappedGamepadDialog.open()
        }
    }
  
    // It would be better to use TextMetrics here, but it always lays out
    // the text slightly more compactly than real Text does in ToolTip,
    // causing unexpected line breaks to be inserted
    Text {
        id: tooltipTextLayoutHelper
        visible: false
        font: ToolTip.toolTip.font
        text: ToolTip.toolTip.text
    }

    // This configures the maximum width of the singleton attached QML ToolTip. If left unconstrained,
    // it will never insert a line break and just extend on forever.
    // Note: ToolTip must be attached to an Item, not ApplicationWindow
    Item {
        id: tooltipHelper
        ToolTip.toolTip.contentWidth: Math.min(tooltipTextLayoutHelper.width, 400)
    }

    function goBack() {
        if (clearOnBack) {
            // Pop all items except the first one
            stackView.pop(null)
            clearOnBack = false
        }
        else {
            stackView.pop()
        }
    }

    StackView {
        id: stackView
        anchors.fill: parent
        anchors.leftMargin: rail.visible ? rail.width : 0
        focus: true

        Component.onCompleted: {
            // Perform our early initialization before constructing
            // the initial view and pushing it to the StackView
            doEarlyInit()
            push(initialView)
        }

        onCurrentItemChanged: {
            // Ensure focus travels to the next view when going back
            if (currentItem) {
                currentItem.forceActiveFocus()
            }
        }

        Keys.onEscapePressed: {
            if (depth > 1) {
                goBack()
            }
            else {
                quitConfirmationDialog.open()
            }
        }

        Keys.onBackPressed: {
            if (depth > 1) {
                goBack()
            }
            else {
                quitConfirmationDialog.open()
            }
        }

        Keys.onMenuPressed: {
            settingsButton.clicked()
        }

        // This is a keypress we've reserved for letting the
        // SdlGamepadKeyNavigation object tell us to show settings
        // when Menu is consumed by a focused control.
        Keys.onHangupPressed: {
            settingsButton.clicked()
        }
    }

    // This timer keeps us polling for 5 minutes of inactivity
    // to allow the user to work with Moonlight on a second display
    // while dealing with configuration issues. This will ensure
    // machines come online even if the input focus isn't on Moonlight.
    Timer {
        id: inactivityTimer
        interval: 5 * 60000
        onTriggered: {
            if (!active && pollingActive) {
                ComputerManager.stopPollingAsync()
                pollingActive = false
            }
        }
    }

    onVisibleChanged: {
        // When we become invisible while streaming is going on,
        // stop polling immediately.
        if (!visible) {
            inactivityTimer.stop()

            if (pollingActive) {
                ComputerManager.stopPollingAsync()
                pollingActive = false
            }
        }
        else if (active) {
            // When we become visible and active again, start polling
            inactivityTimer.stop()

            // Restart polling if it was stopped
            if (!pollingActive) {
                ComputerManager.startPolling()
                pollingActive = true
            }
        }

        // Poll for gamepad input only when the window is in focus
        SdlGamepadKeyNavigation.notifyWindowFocus(visible && active)
    }

    onActiveChanged: {
        if (active) {
            // Stop the inactivity timer
            inactivityTimer.stop()

            // Restart polling if it was stopped
            if (!pollingActive) {
                ComputerManager.startPolling()
                pollingActive = true
            }
        }
        else {
            // Start the inactivity timer to stop polling
            // if focus does not return within a few minutes.
            inactivityTimer.restart()
        }

        // Poll for gamepad input only when the window is in focus
        SdlGamepadKeyNavigation.notifyWindowFocus(visible && active)
    }

    // Workaround for lack of instanceof in Qt 5.9.
    //
    // Based on https://stackoverflow.com/questions/13923794/how-to-do-a-is-a-typeof-or-instanceof-in-qml
    function qmltypeof(obj, className) { // QtObject, string -> bool
        if (!obj) return false
        // className plus "(" is the class instance without modification
        // className plus "_QML" is the class instance with user-defined properties
        var str = obj.toString();
        return str.startsWith(className + "(") || str.startsWith(className + "_QML");
    }

    function navigateTo(url, objectType)
    {
        var existingItem = stackView.find(function(item, index) {
            return qmltypeof(item, objectType)
        })

        if (existingItem !== null) {
            // Pop to the existing item
            stackView.pop(existingItem)
        }
        else {
            // Create a new item
            stackView.push(url)
        }
    }

    Rectangle {
        id: rail
        visible: isDesktopShell
        width: 60
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        color: "#17181a"

        Rectangle {
            anchors.right: parent.right
            width: 1
            height: parent.height
            color: "#2d3035"
        }

        Column {
            anchors.top: parent.top
            anchors.topMargin: 26
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14

            AndromedaButton {
                width: 38
                icon.source: "qrc:/res/host-monitor.svg"
                selected: inHosts
                Accessible.name: qsTr("Hosts")
                ToolTip.text: Accessible.name
                onClicked: stackView.pop(null)
            }

            AndromedaButton {
                width: 38
                icon.source: "qrc:/res/library-grid.svg"
                selected: inLibrary
                Accessible.name: qsTr("Library")
                ToolTip.text: Accessible.name
                onClicked: showLibrary()
            }

            AndromedaButton {
                id: settingsButton
                width: 38
                icon.source: "qrc:/res/settings.svg"
                selected: inSettings
                Accessible.name: qsTr("Settings")
                ToolTip.text: Accessible.name
                onClicked: navigateTo("qrc:/gui/SettingsView.qml", "SettingsView")
            }
        }

        AndromedaButton {
            id: helpButton
            visible: SystemProperties.hasBrowser
            width: 38
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 12
            anchors.horizontalCenter: parent.horizontalCenter
            icon.source: "qrc:/res/question_mark.svg"
            Accessible.name: qsTr("Help")
            ToolTip.text: Accessible.name
            onClicked: Qt.openUrlExternally("https://github.com/wjbeckett/artemis/wiki/Setup-Guide")
        }
    }

    Shortcut {
        sequence: StandardKey.New
        enabled: inHosts || (inLibrary && qmltypeof(page, "PcView"))
        onActivated: addPcDialog.open()
    }

    Shortcut {
        sequence: StandardKey.Preferences
        onActivated: settingsButton.clicked()
    }

    Shortcut {
        sequence: StandardKey.HelpContents
        enabled: SystemProperties.hasBrowser
        onActivated: helpButton.clicked()
    }

    header: Rectangle {
        height: 55
        color: "#17181a"

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: "#2d3035"
        }

        Image {
            visible: isDesktopShell
            anchors.left: parent.left
            anchors.leftMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            height: 30
            sourceSize.width: 60
            sourceSize.height: 60
            source: "qrc:/res/andromeda-mark.svg"
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: isDesktopShell ? 86 : 22
            anchors.rightMargin: 26
            spacing: 12

            Label {
                Layout.fillWidth: true
                text: inHosts ? qsTr("Hosts") : inLibrary ? qsTr("Library") : page ? page.objectName : ""
                elide: Text.ElideRight
                font.pixelSize: 20
                font.weight: Font.DemiBold
            }

            AndromedaButton {
                visible: inLibrary && page && qmltypeof(page, "AppView")
                text: visible ? page.objectName + "  ▾" : ""
                Accessible.name: qsTr("Switch library host")
                onClicked: {
                    stackView.pop(null, StackView.Immediate)
                    stackView.push("qrc:/gui/PcView.qml", { libraryPicker: true })
                }
            }

            TextField {
                id: pageSearch
                Layout.preferredWidth: window.width >= 850 ? 212 : 130
                visible: inHosts || inLibrary
                placeholderText: qsTr("Search")
                Accessible.name: placeholderText
                font.pixelSize: 13
                leftPadding: 14
                rightPadding: 14
                selectByMouse: true
                background: Rectangle {
                    implicitHeight: 34
                    radius: 17
                    color: "#1b1d20"
                    border.color: pageSearch.activeFocus ? "#398df0" : "#2d3035"
                }
                onTextEdited: if (visible && page) page.searchQuery = text

                Connections {
                    target: window
                    function onPageChanged() {
                        pageSearch.text = inHosts || inLibrary ? page.searchQuery : ""
                    }
                }
            }

            AndromedaButton {
                visible: inHosts || (inLibrary && qmltypeof(page, "PcView"))
                primary: true
                text: qsTr("+ Add PC")
                onClicked: addPcDialog.open()
            }

            Label {
                visible: inSettings
                color: "#a1a5ae"
                text: qsTr("Version %1").arg(SystemProperties.versionString)
            }

            AndromedaButton {
                id: updateButton
                property string browserUrl
                visible: browserUrl.length > 0 && SystemProperties.hasBrowser
                icon.source: "qrc:/res/update.svg"
                Accessible.name: qsTr("Update available")
                ToolTip.text: Accessible.name
                onClicked: Qt.openUrlExternally(browserUrl)
                Component.onCompleted: {
                    AutoUpdateChecker.onUpdateAvailable.connect(function(version, url) {
                        updateButton.browserUrl = url
                    })
                    AutoUpdateChecker.start()
                }
            }

            AndromedaButton {
                visible: stackView.depth > 1
                icon.source: "qrc:/res/arrow_left.svg"
                Accessible.name: qsTr("Back")
                ToolTip.text: Accessible.name
                onClicked: goBack()
            }
        }
    }

    footer: Rectangle {
        visible: isDesktopShell
        height: visible ? 30 : 0
        color: "#17181a"

        Rectangle { width: parent.width; height: 1; color: "#2d3035" }

        Label {
            anchors.left: parent.left
            anchors.leftMargin: 86
            anchors.verticalCenter: parent.verticalCenter
            color: "#a1a5ae"
            font.pixelSize: 11
            text: inLibrary && qmltypeof(page, "AppView") ? page.objectName : qsTr("Artemis")
        }
    }

    ErrorMessageDialog {
        id: noHwDecoderDialog
        text: qsTr("No functioning hardware accelerated video decoder was detected by Artemis. " +
                   "Your streaming performance may be severely degraded in this configuration.")
        helpText: qsTr("Click the Help button for more information on solving this problem.")
        helpUrl: "https://github.com/wjbeckett/artemis/wiki/Fixing-Hardware-Decoding-Problems"
    }

    ErrorMessageDialog {
        id: xWaylandDialog
        text: qsTr("Hardware acceleration doesn't work on XWayland. Continuing on XWayland may result in poor streaming performance. " +
                   "Try running with QT_QPA_PLATFORM=wayland or switch to X11.")
        helpText: qsTr("Click the Help button for more information.")
        helpUrl: "https://github.com/wjbeckett/artemis/wiki/Fixing-Hardware-Decoding-Problems"
    }

    NavigableMessageDialog {
        id: wow64Dialog
        standardButtons: Dialog.Ok | Dialog.Cancel
        text: qsTr("This version of Artemis isn't optimized for your PC. Please download the '%1' version of Artemis for the best streaming performance.").arg(SystemProperties.friendlyNativeArchName)
        onAccepted: {
            Qt.openUrlExternally("https://github.com/wjbeckett/artemis/releases");
        }
    }

    ErrorMessageDialog {
        id: unmappedGamepadDialog
        property string unmappedGamepads : ""
        text: qsTr("Artemis detected gamepads without a mapping:") + "\n" + unmappedGamepads
        helpTextSeparator: "\n\n"
        helpText: qsTr("Click the Help button for information on how to map your gamepads.")
        helpUrl: "https://github.com/wjbeckett/artemis/wiki/Gamepad-Mapping"
    }

    // This dialog appears when quitting via keyboard or gamepad button
    NavigableMessageDialog {
        id: quitConfirmationDialog
        standardButtons: Dialog.Yes | Dialog.No
        text: qsTr("Are you sure you want to quit?")
        // For keyboard/gamepad navigation
        onAccepted: Qt.quit()
    }

    // HACK: This belongs in StreamSegue but keeping a dialog around after the parent
    // dies can trigger bugs in Qt 5.12 that cause the app to crash. For now, we will
    // host this dialog in a QML component that is never destroyed.
    //
    // To repro: Start a stream, cut the network connection to trigger the "Connection
    // terminated" dialog, wait until the app grid times out back to the PC grid, then
    // try to dismiss the dialog.
    ErrorMessageDialog {
        id: streamSegueErrorDialog

        property bool quitAfter: false

        onClosed: {
            if (quitAfter) {
                Qt.quit()
            }

            // StreamSegue assumes its dialog will be re-created each time we
            // start streaming, so fake it by wiping out the text each time.
            text = ""
        }
    }

    NavigableDialog {
        id: addPcDialog
        property string label: qsTr("Enter the IP address of your host PC:")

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
                ComputerManager.addNewHostManually(editText.text.trim())
            }
        }

        ColumnLayout {
            Label {
                text: addPcDialog.label
                font.bold: true
            }

            TextField {
                id: editText
                Layout.fillWidth: true
                focus: true

                Keys.onReturnPressed: {
                    addPcDialog.accept()
                }

                Keys.onEnterPressed: {
                    addPcDialog.accept()
                }
            }
        }
    }
}
