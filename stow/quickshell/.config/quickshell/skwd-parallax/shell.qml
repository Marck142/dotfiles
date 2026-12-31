import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root

    property bool isStatic: false
    property bool slideEnabled: false
    property var monitors: ({})
    property var pan: ({})
    property real version: 0
    property var screenWindows: ({})

    readonly property string statePath: Quickshell.env("HOME") + "/.cache/skwd-wall/span/parallax.json"

    FileView {
        id: stateFile
        path: root.statePath
        preload: true
        watchChanges: true
        onLoaded: root.parseState()
        onFileChanged: {
            reload();
            root.parseState();
        }
    }

    function parseState() {
        try {
            var s = JSON.parse(stateFile.text() || "{}");
            root.isStatic = !!s.static;
            root.slideEnabled = s.slide === undefined ? false : !!s.slide;
            root.monitors = s.monitors || ({});
            root.pan = s.pan || ({});
            root.version = s.version || 0;
        } catch (e) {
            console.log("skwd-parallax: bad state: " + e);
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            property var scr: modelData
            property string screenName: scr && scr.name ? String(scr.name) : ""
            screen: scr
            property HyprlandMonitor monitor: (scr && Hyprland) ? Hyprland.monitorFor(scr) : null
            property int wsId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
            property int lastWsId: -1
            property string img: (root.isStatic && root.monitors && root.monitors[screenName])
                ? String(root.monitors[screenName]) : ""
            // Широкая полоса для одного монитора (>1), на двух мониторах = 1.
            property real panFactor: (root.slideEnabled && root.pan && root.pan[screenName])
                ? Number(root.pan[screenName]) : 1
            // 0 — левый край обоев (воркспейс 1), 1 — правый край (воркспейс 10).
            function desiredProgress() {
                return root.slideEnabled ? Math.max(0, Math.min(1, (wsId - 1) / 9)) : 0;
            }
            property real panProgress: 0

            visible: root.isStatic && img.length > 0
            color: "#0a0a0d"
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "skwd-parallax"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore

            Component.onCompleted: {
                if (screenName.length > 0)
                    root.screenWindows[screenName] = win;
                panProgress = desiredProgress();
            }
            Component.onDestruction: if (screenName.length > 0 && root.screenWindows[screenName] === win) delete root.screenWindows[screenName]

            Image {
                x: -win.panProgress * (width - win.width)
                y: 0
                width: win.width * win.panFactor
                height: win.height
                source: win.img
                fillMode: Image.PreserveAspectCrop
                cache: false
                asynchronous: true
                smooth: true
            }

            function resetPan() {
                panAnim.stop();
                panProgress = desiredProgress();
            }

            onWsIdChanged: {
                var first = lastWsId < 0;
                lastWsId = wsId;
                if (first || !visible || !root.slideEnabled || width <= 0) {
                    resetPan();
                    return;
                }
                var target = desiredProgress();
                panAnim.stop();
                panAnim.from = panProgress;
                panAnim.to = target;
                panAnim.start();
            }

            onVisibleChanged: if (visible) resetPan()
            onWidthChanged: resetPan()
            onHeightChanged: resetPan()
            onImgChanged: resetPan()
            onPanFactorChanged: resetPan()

            NumberAnimation {
                id: panAnim
                target: win
                property: "panProgress"
                duration: 280
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.12, 0.95, 0.22, 1.05]
            }
        }
    }
}
