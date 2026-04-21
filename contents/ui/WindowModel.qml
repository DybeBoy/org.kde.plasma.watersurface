import QtQuick
import QtQuick.Window
import org.kde.taskmanager as TaskManager
import org.kde.kitemmodels as KItemModels

// ---------------------------------------------------------------------------
// WindowModel — smart-pause helper
//
// Exposes `shouldPause: bool` — true when a maximised or fullscreen,
// non-minimised window covers THIS screen, after excluding any AppIds listed
// in `excludeList` (comma-separated, case-insensitive).
//
// Exclusion uses direct model.data() calls with the AbstractTasksModel.AppId
// enum — the same approach used by the official KDE taskbar ContextMenu.qml.
// No Instantiators are used, avoiding all delegate lifecycle / role-name
// injection issues that caused previous implementations to fail.
//
// Qt.callLater() deduplicates rapid signal bursts into one recomputePause()
// call after all model rows have settled.
// ---------------------------------------------------------------------------
Item {
    id: windowModel

    // Screen geometry for this wallpaper instance in virtual (global) coordinates.
    // Must be set by the parent WallpaperItem.
    property rect   screenRect:  Qt.rect(0, 0, 1920, 1080)

    // Comma-separated AppIds to ignore when deciding whether to pause.
    property string excludeList: ""

    // Parsed exclusion set — plain JS object used as a hash for O(1) lookup.
    // Rebuilt whenever excludeList changes.
    readonly property var excludeSet: {
        var set = {}
        if (excludeList.trim().length > 0) {
            excludeList.split(",").forEach(function(e) {
                var t = e.trim().toLowerCase()
                if (t.length > 0) set[t] = true
            })
        }
        return set
    }

    // True = simulation should stop.  Written only by recomputePause().
    property bool shouldPause: false

    // Scan fullscreenModel and maximisedModel using model.data() + the
    // AbstractTasksModel.AppId enum — exactly as KDE's ContextMenu.qml does.
    // Returns true (and sets shouldPause) as soon as one non-excluded window
    // is found; sets false only after both models are exhausted.
    function recomputePause() {
        var excl = windowModel.excludeSet
        var i, idx, appId

        for (i = 0; i < fullscreenModel.count; i++) {
            idx   = fullscreenModel.index(i, 0)
            appId = fullscreenModel.data(idx, TaskManager.AbstractTasksModel.AppId)
            if (!excl[(appId || "").toLowerCase()]) {
                windowModel.shouldPause = true
                return
            }
        }
        for (i = 0; i < maximisedModel.count; i++) {
            idx   = maximisedModel.index(i, 0)
            appId = maximisedModel.data(idx, TaskManager.AbstractTasksModel.AppId)
            if (!excl[(appId || "").toLowerCase()]) {
                windowModel.shouldPause = true
                return
            }
        }
        windowModel.shouldPause = false
    }

    // Re-check whenever the exclusion list changes.
    onExcludeSetChanged: Qt.callLater(recomputePause)

    // -------------------------------------------------------------------------
    // Task manager data sources
    // -------------------------------------------------------------------------
    TaskManager.VirtualDesktopInfo { id: virtualDesktopInfo }
    TaskManager.ActivityInfo       { id: activityInfo }

    TaskManager.TasksModel {
        id: tasksModel
        sortMode:           TaskManager.TasksModel.SortVirtualDesktop
        groupMode:          TaskManager.TasksModel.GroupDisabled
        activity:           activityInfo.currentActivity
        virtualDesktop:     virtualDesktopInfo.currentDesktop
        screenGeometry:     windowModel.screenRect
        filterByActivity:       true
        filterByVirtualDesktop: true
        filterByScreen:         true

        Component.onCompleted: {
            notMinimisedModel.sourceModel = tasksModel
        }
    }

    // Step 1: exclude minimised windows.
    KItemModels.KSortFilterProxyModel {
        id:                      notMinimisedModel
        filterRoleName:          "IsMinimized"
        filterRegularExpression: /false/

        onSourceModelChanged: {
            maximisedModel.sourceModel  = notMinimisedModel
            fullscreenModel.sourceModel = notMinimisedModel
        }
    }

    // Step 2a: keep only maximised windows.
    KItemModels.KSortFilterProxyModel {
        id:                      maximisedModel
        filterRoleName:          "IsMaximized"
        filterRegularExpression: /true/

        // Trigger recomputePause whenever the set of maximised windows changes.
        onRowsInserted: Qt.callLater(windowModel.recomputePause)
        onRowsRemoved:  Qt.callLater(windowModel.recomputePause)
        onModelReset:   Qt.callLater(windowModel.recomputePause)
    }

    // Step 2b: keep only fullscreen windows.
    KItemModels.KSortFilterProxyModel {
        id:                      fullscreenModel
        filterRoleName:          "IsFullScreen"
        filterRegularExpression: /true/

        onRowsInserted: Qt.callLater(windowModel.recomputePause)
        onRowsRemoved:  Qt.callLater(windowModel.recomputePause)
        onModelReset:   Qt.callLater(windowModel.recomputePause)
    }
}
