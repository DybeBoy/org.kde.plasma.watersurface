import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import org.kde.kitemmodels as KItemModels

Kirigami.FormLayout {
    id: root

    // twinFormLayouts aligns this form with others in the wallpaper settings
    // dialog so labels line up correctly across sections.
    twinFormLayouts: parentLayout

    // -------------------------------------------------------------------------
    // KConfig bindings — any property prefixed with cfg_ is automatically
    // two-way bound to the corresponding KConfig entry by Plasma's config system.
    // -------------------------------------------------------------------------
    property alias cfg_ImagePath:        imagePathField.text
    property alias cfg_WaveSpeed:        waveSpeedSlider.value
    property alias cfg_Damping:          dampingSlider.value
    property alias cfg_DistortionStrength: distortionSlider.value
    property alias cfg_SpecularIntensity:  specularSlider.value
    property alias cfg_DropletsEnabled:  dropletsCheckBox.checked
    property alias cfg_DropletsRate:     dropletsRateSlider.value
    property alias cfg_SmartPause:       smartPauseCheckBox.checked
    property alias cfg_StandbyDelay:     standbyDelaySpinBox.value
    property alias cfg_PauseExcludeList: pauseExcludeField.text

    // ComboBox cannot use alias directly — synced manually below.
    property int cfg_SimulationResolution: 512
    property int cfg_SimulationFPS: 60
    property int cfg_StandbyFPS: 10

    // =========================================================================
    // Background Image
    // =========================================================================
    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Background")
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Image:")
        spacing: Kirigami.Units.smallSpacing

        QQC2.TextField {
            id:               imagePathField
            placeholderText:  i18n("Leave empty for dark blue fallback")
            Layout.fillWidth: true
            Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        }

        QQC2.Button {
            text:    i18n("Browse…")
            icon.name: "document-open"
            onClicked: imageFileDialog.open()
        }

        QQC2.Button {
            text:    i18n("Clear")
            icon.name: "edit-clear"
            onClicked: imagePathField.text = ""
        }
    }

    FileDialog {
        id:          imageFileDialog
        title:       i18n("Select Background Image")
        nameFilters: [
            i18n("Image files (*.jpg *.jpeg *.png *.bmp *.webp *.tiff)"),
            i18n("All files (*)")
        ]
        onAccepted: {
            // Convert "file:///path/to/image.jpg" → "/path/to/image.jpg"
            var path = selectedFile.toString()
            if (path.startsWith("file:///")) {
                path = path.slice(7)   // removes "file://" → "/path/..."
            }
            imagePathField.text = path
        }
    }

    // =========================================================================
    // Water Physics
    // =========================================================================
    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Water Physics")
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Wave speed:")
        spacing: Kirigami.Units.smallSpacing

        QQC2.Slider {
            id:    waveSpeedSlider
            from:  0.1
            to:    1.0
            stepSize: 0.01
            Layout.preferredWidth: Kirigami.Units.gridUnit * 12
        }
        QQC2.Label {
            text: waveSpeedSlider.value.toFixed(2)
            Layout.minimumWidth: Kirigami.Units.gridUnit * 2
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Damping:")
        spacing: Kirigami.Units.smallSpacing

        QQC2.Slider {
            id:    dampingSlider
            from:  0.950
            to:    0.999
            stepSize: 0.001
            Layout.preferredWidth: Kirigami.Units.gridUnit * 12
        }
        QQC2.Label {
            text: dampingSlider.value.toFixed(3)
            Layout.minimumWidth: Kirigami.Units.gridUnit * 2
        }
    }

    // =========================================================================
    // Visual Quality
    // =========================================================================
    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Visual Quality")
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Distortion strength:")
        spacing: Kirigami.Units.smallSpacing

        QQC2.Slider {
            id:    distortionSlider
            from:  0.0
            to:    0.05
            stepSize: 0.001
            Layout.preferredWidth: Kirigami.Units.gridUnit * 12
        }
        QQC2.Label {
            text: distortionSlider.value.toFixed(3)
            Layout.minimumWidth: Kirigami.Units.gridUnit * 2
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Specular intensity:")
        spacing: Kirigami.Units.smallSpacing

        QQC2.Slider {
            id:    specularSlider
            from:  0.0
            to:    1.0
            stepSize: 0.01
            Layout.preferredWidth: Kirigami.Units.gridUnit * 12
        }
        QQC2.Label {
            text: specularSlider.value.toFixed(2)
            Layout.minimumWidth: Kirigami.Units.gridUnit * 2
        }
    }

    // Resolution is fixed at 512 — the ComboBox has been removed.
    // The cfg_ property above keeps the KConfig entry at its default.

    // =========================================================================
    // Water Droplets
    // =========================================================================
    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Water Droplets")
    }

    QQC2.CheckBox {
        id:   dropletsCheckBox
        Kirigami.FormData.label: i18n("Random droplets:")
        text: i18n("Enable water droplets")
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Droplets per minute:")
        spacing: Kirigami.Units.smallSpacing
        visible: dropletsCheckBox.checked

        QQC2.Slider {
            id:       dropletsRateSlider
            from:     1
            to:       1920
            stepSize: 1
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
        }
        QQC2.Label {
            text: dropletsRateSlider.value.toFixed(0)
            Layout.minimumWidth: Kirigami.Units.gridUnit * 2
        }
    }

    // =========================================================================
    // Performance
    // =========================================================================
    Kirigami.Separator {
        Kirigami.FormData.isSection: true
        Kirigami.FormData.label: i18n("Performance")
    }

    QQC2.CheckBox {
        id:   smartPauseCheckBox
        Kirigami.FormData.label: i18n("Smart pause:")
        text: i18n("Pause simulation when a window covers the desktop")
    }

    QQC2.Label {
        text: i18n("Stops GPU processing when a maximised or fullscreen\nwindow is visible, saving power and GPU resources.")
        font.italic: true
        wrapMode: Text.WordWrap
        Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        opacity: 0.7
        visible: smartPauseCheckBox.checked
    }

    // -- Exclusion list -------------------------------------------------------

    QQC2.TextField {
        id: pauseExcludeField
        Kirigami.FormData.label: i18n("Exclude from pause:")
        visible: smartPauseCheckBox.checked
        placeholderText: i18n("e.g. org.kde.konsole, kitty, Alacritty")
        Layout.preferredWidth: Kirigami.Units.gridUnit * 22
    }

    QQC2.Label {
        visible: smartPauseCheckBox.checked
        text: i18n("Comma-separated AppIds. Fullscreen/maximised windows\nmatching these IDs will not trigger the pause.")
        font.italic: true
        wrapMode: Text.WordWrap
        Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        opacity: 0.7
    }

    // -- Live window readout --------------------------------------------------
    // Shows the AppId of every non-minimised window the task model sees,
    // so the user knows exactly what to type without needing xprop.

    // Local (config-only) task model — no screen filter, shows everything.
    TaskManager.TasksModel {
        id: configTasksModel
        sortMode:           TaskManager.TasksModel.SortVirtualDesktop
        groupMode:          TaskManager.TasksModel.GroupDisabled
        filterByActivity:   false
        filterByScreen:     false
    }

    KItemModels.KSortFilterProxyModel {
        id: configNotMinimised
        sourceModel:             configTasksModel
        filterRoleName:          "IsMinimized"
        filterRegularExpression: /false/
    }

    ColumnLayout {
        visible: smartPauseCheckBox.checked
        Kirigami.FormData.label: i18n("Open windows:")
        spacing: 2

        QQC2.Label {
            text: i18n("Click an AppId to append it to the exclusion list.")
            font.italic: true
            opacity: 0.7
        }

        Repeater {
            model: configNotMinimised

            RowLayout {
                spacing: Kirigami.Units.smallSpacing
                // Access roles via model object — required property doesn't
                // work reliably with TasksModel uppercase role names.
                required property var model

                QQC2.Label {
                    text: {
                        var state = []
                        if (parent.model.IsFullScreen) state.push(i18n("fullscreen"))
                        if (parent.model.IsMaximized)  state.push(i18n("maximised"))
                        return state.length ? "[" + state.join(", ") + "]" : ""
                    }
                    font.bold: parent.model.IsFullScreen || parent.model.IsMaximized
                    opacity:   (parent.model.IsFullScreen || parent.model.IsMaximized) ? 1.0 : 0.5
                    Layout.minimumWidth: Kirigami.Units.gridUnit * 8
                }

                QQC2.Button {
                    text: parent.model.AppId || i18n("(unknown)")
                    flat: true
                    enabled: (parent.model.AppId || "").length > 0
                    onClicked: {
                        var cur = pauseExcludeField.text.trim()
                        var id  = (parent.model.AppId || "").trim()
                        var existing = cur.split(",").map(function(s){ return s.trim().toLowerCase() })
                        if (existing.indexOf(id.toLowerCase()) === -1) {
                            pauseExcludeField.text = cur.length > 0 ? cur + ", " + id : id
                        }
                    }
                }

                QQC2.Label {
                    text: parent.model.display || ""
                    elide: Text.ElideRight
                    opacity: 0.6
                    Layout.fillWidth: true
                }
            }
        }
    }

    QQC2.ComboBox {
        id: fpsComboBox
        Kirigami.FormData.label: i18n("Simulation FPS:")

        model: [
            { label: i18n("30 FPS"),  fps: 30  },
            { label: i18n("60 FPS"),  fps: 60  },
            { label: i18n("120 FPS"), fps: 120 }
        ]
        textRole: "label"

        onActivated: cfg_SimulationFPS = model[currentIndex].fps

        Component.onCompleted: {
            if      (cfg_SimulationFPS === 30)  currentIndex = 0
            else if (cfg_SimulationFPS === 120) currentIndex = 2
            else                               currentIndex = 1
        }
    }

    QQC2.Label {
        text: i18n("Lower FPS reduces GPU usage. 60 FPS is recommended.")
        font.italic: true
        opacity: 0.7
    }

    QQC2.ComboBox {
        id: standbyFpsComboBox
        Kirigami.FormData.label: i18n("Standby FPS:")

        model: [
            { label: i18n("5 FPS"),  fps: 5  },
            { label: i18n("10 FPS"), fps: 10 },
            { label: i18n("20 FPS"), fps: 20 },
            { label: i18n("30 FPS"), fps: 30 }
        ]
        textRole: "label"

        onActivated: cfg_StandbyFPS = model[currentIndex].fps

        Component.onCompleted: {
            if      (cfg_StandbyFPS === 5)  currentIndex = 0
            else if (cfg_StandbyFPS === 20) currentIndex = 2
            else if (cfg_StandbyFPS === 30) currentIndex = 3
            else                            currentIndex = 1
        }
    }

    RowLayout {
        Kirigami.FormData.label: i18n("Standby after:")
        spacing: Kirigami.Units.smallSpacing

        QQC2.SpinBox {
            id:   standbyDelaySpinBox
            from: 1
            to:   60
            value: cfg_StandbyDelay
            onValueModified: cfg_StandbyDelay = value
        }
        QQC2.Label { text: i18n("seconds of no interaction") }
    }

    QQC2.Label {
        text: i18n("Standby mode reduces GPU usage when the wallpaper is not being interacted with.\nThe effective FPS is automatically raised if needed to keep wave speed correct.")
        font.italic: true
        wrapMode: Text.WordWrap
        Layout.maximumWidth: Kirigami.Units.gridUnit * 26
        opacity: 0.7
    }
}
