import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root

    property bool isActive: false
    property string kind: "static"          // "static" | "video"
    property bool slideEnabled: false
    property var monitors: ({})
    property var pan: ({})
    property real version: 0
    property var screenWindows: ({})

    readonly property string statePath: Quickshell.env("HOME") + "/.cache/skwd-wall/span/parallax.json"

    // Границы виртуального рабочего стола (для span-видео на нескольких мониторах).
    property var virtualBounds: {
        var list = Quickshell.screens;
        if (!list || list.length === 0)
            return { x: 0, y: 0, w: 0, h: 0 };
        var minX = list[0].x, minY = list[0].y;
        var maxX = list[0].x + list[0].width, maxY = list[0].y + list[0].height;
        for (var i = 1; i < list.length; i++) {
            var s = list[i];
            minX = Math.min(minX, s.x);
            minY = Math.min(minY, s.y);
            maxX = Math.max(maxX, s.x + s.width);
            maxY = Math.max(maxY, s.y + s.height);
        }
        return { x: minX, y: minY, w: maxX - minX, h: maxY - minY };
    }

    function fileUrl(path) {
        if (!path)
            return "";
        if (String(path).indexOf("file://") === 0)
            return String(path);
        return "file://" + String(path).split("/").map(encodeURIComponent).join("/");
    }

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
            root.isActive = s.active !== undefined ? !!s.active : !!s.static;
            root.kind = s.kind || "static";
            root.slideEnabled = s.slide === undefined ? false : !!s.slide;
            root.monitors = s.monitors || ({});
            root.pan = s.pan || ({});
            root.version = s.version || 0;
        } catch (e) {
            console.log("skwd-parallax: bad state: " + e);
        }
    }

    component ParallaxWindow: PanelWindow {
        id: win
        required property var modelData
        property var scr: modelData
        property string screenName: scr && scr.name ? String(scr.name) : ""
        screen: scr
        property HyprlandMonitor monitor: (scr && Hyprland) ? Hyprland.monitorFor(scr) : null
        property int wsId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : 1
        property int lastWsId: -1
        property string img: (root.isActive && root.monitors && root.monitors[screenName])
            ? String(root.monitors[screenName]) : ""
        // Широкая полоса для одного монитора (>1), на нескольких мониторах = 1.
        property real panFactor: (root.slideEnabled && root.pan && root.pan[screenName])
            ? Number(root.pan[screenName]) : 1

        // 0 — левый край обоев (воркспейс 1), 1 — правый край (воркспейс 10).
        function desiredProgress() {
            return root.slideEnabled ? Math.max(0, Math.min(1, (wsId - 1) / 9)) : 0;
        }
        property real panProgress: 0

        visible: root.isActive && img.length > 0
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

        Loader {
            id: mediaLoader
            anchors.fill: parent
            active: win.img.length > 0
            sourceComponent: root.kind === "video" ? videoComp : imageComp
            onLoaded: {
                if (root.kind === "video" && item) {
                    try { item.play(); } catch (e) {}
                }
            }
        }

        Component {
            id: imageComp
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
        }

        Component {
            id: videoComp
            Video {
                x: root.slideEnabled
                    ? -win.panProgress * (width - win.width)
                    : -(win.scr.x - root.virtualBounds.x)
                y: root.slideEnabled ? 0 : -(win.scr.y - root.virtualBounds.y)
                width: root.slideEnabled ? win.width * win.panFactor : root.virtualBounds.w
                height: root.slideEnabled ? win.height : root.virtualBounds.h
                source: root.fileUrl(win.img)
                fillMode: VideoOutput.PreserveAspectCrop
                loops: MediaPlayer.Infinite
                muted: true
                autoPlay: true
                onErrorOccurred: function(error, errorString) {
                    console.log("skwd-parallax video error: " + error + " " + errorString);
                }
            }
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

    Variants {
        model: Quickshell.screens
        delegate: ParallaxWindow {}
    }
}
