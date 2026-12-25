// Native Cocoa capture, wall-clock measurements of a continuous gesture and an interruption.
import QtQuick
import Hyperbox
import Hyperbox.Ui
import "../../../crates/ui/tests/support"

Item {
    id: test
    readonly property bool busy: driver.busy
    readonly property int timeout: 45000
    Main { id: main; width: 1280; height: 832 }
    property var view: null
    property var wheel: null
    property var settings: null
    property var point: null
    property string label: ""
    property bool done: false
    property int packet: 0
    property int expected: 0
    property real startY: 0
    property real endY: 0
    property real touchY: 0
    property real started: 0
    property real last: 0
    property real lastFrame: 0
    property var frames: []
    property var gaps: []
    property var dispatch: []
    property int mismatches: 0
    property int moves: 0
    property real maxError: 0
    property int lateFrames: 0
    property int num: 0
    property bool stock: false
    property bool control: false
    property bool measuring: false
    property real settleAt: 0
    function find(item, predicate) {
        for (const c of item.children) {
            if (c.visible && predicate(c)) return c
            if (c.visible) {
                const found = find(c, predicate)
                if (found) return found
            }
        }
        return null
    }
    function send(dy, phase) {
        const t = Clock.micros()
        WheelInput.sendAt(point.x, point.y, 0, dy, 0, 2*dy, phase, true, Qt.NoModifier, t/1000)
        if (measuring && phase === Qt.ScrollUpdate) {
            dispatch.push((Clock.micros()-t)/1000)
            if (last > 0) gaps.push((t-last)/1000)
            last = t
            expected -= dy
            const error = Math.abs(view.contentY-startY-expected)
            if (error > 0.01) mismatches++
            maxError = Math.max(error, maxError)
        }
    }
    readonly property string folder: Qt.application.arguments[2].replace(/[^/]+$/, "")
    property bool saving: false
    property int frame: 0
    property bool recording: false
    property string phaseText: "At rest"
    Rectangle {
        parent: main.contentItem
        z: 1200
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        color: "#18181b"
        height: detail.implicitHeight + 20
        width: detail.implicitWidth + 30
        Text {
            id: detail
            color: "white"
            font.pixelSize: 17
            anchors.centerIn: parent
            text: test.phaseText + "   •   Input " + test.expected + " pt   •   Travel " + (test.view ? (test.view.contentY-test.startY).toFixed(1) : "0") + " pt"
        }
    }
    Timer {
        id: film
        repeat: true
        interval: 25
        running: recording
        onTriggered: {
            if (saving) return
            saving = true
            const file = folder + String(frame++).padStart(4,"0") + ".png"
            main.contentItem.grabToImage(result => {
                if (!result.saveToFile(file)) console.error("SAVE FAILED",file)
                saving = false
                if (frame === 60) {
                    recording = false
                    send(0, Qt.ScrollEnd)
                    done = true
                }
            }, Qt.size(960,624))
        }
    }
    Timer {
        id: events
        repeat: true
        interval: 25
        onTriggered: {
            const deltas = [-4,-8,-10,-10,-12,-10,-8,-6,-4,-3,-2,-1]
            if (packet === 10) send(0, Qt.ScrollBegin)
            if (packet >= 11 && packet <= 22) {
                const i = packet - 11
                phaseText = i < 4 ? "Fingers moving" : "System momentum"
                expected -= deltas[i]
                send(deltas[i], i < 4 ? Qt.ScrollUpdate : Qt.ScrollMomentum)

            } else if (packet === 23) {
                phaseText = "ScrollEnd"
                console.warn("END", Clock.micros(),wheel.samples.length)
                send(0, Qt.ScrollEnd)
                endY = view.contentY
            } else if (packet === 25) {
                phaseText = "Two fingers held still"
                touchY = view.contentY
                send(0, Qt.ScrollBegin)
                send(0, Qt.ScrollUpdate)
            } else if (packet === 37) {
                console.warn("PAUSE", "end",endY-startY,"held",view.contentY-touchY,"extra",view.contentY-endY)
                events.stop()
            }
            packet++
        }
    }
    StepDriver {
        id: driver
        windows: [main]
        timeout: 9000
        steps: [
            { what: "mail", until: () => main.visible && JSON.parse(MailService.accountsJson).length > 0, then: () => main.openSettingsSection("Appearance") },
            { what: "appearance", until: () => {
                settings = find(main.contentItem, c => c.pages !== undefined && c.appearance !== undefined)
                view = find(main.contentItem, c => c.title === "Appearance" && c.flickable !== undefined && c.width > 200)?.flickable ?? null
                return view && view.contentHeight-view.height > 1750
            }, then: () => {
                settings.appearance.motion = "full"
                settings.appearance.mode = "dark"
                test.Window.window.visible = false
                wheel = view.children.find(c => c.touchpadFactor !== undefined)
                settleAt = Clock.micros()+900000
                console.warn("VIEW",view.width,view.height,view.contentHeight,wheel.touchpadFactor,main.screen.refreshRate)
            } },
            { what: "ready", until: () => Clock.micros() > settleAt && Theme.motionScale === 1, then: () => {
                view.contentY = 100
                startY = view.contentY
                point = view.mapToItem(null, view.width/2, 300)
                recording = true
                events.start()
            } },
            { what: "done", until: () => done, then: () => {
                console.warn("TIMING DONE")
                Qt.exit(0)
            } }
        ]
    }
}
