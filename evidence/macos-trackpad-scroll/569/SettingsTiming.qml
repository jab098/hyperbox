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
    property real expected: 0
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
            expected -= dy * wheel.touchpadFactor
            const error = Math.abs(view.contentY-startY-expected)
            if (error > 0.01) mismatches++
            maxError = Math.max(error, maxError)
        }
    }
    function stats(vals) {
        const v = vals.slice().sort((a,b) => a-b)
        return [v.length, v[Math.floor(v.length*0.50)], v[Math.floor(v.length*0.95)], v[v.length-1]]
    }
    Connections {
        target: main
        function onFrameSwapped() {
            if (!test.measuring) return
            const t = Clock.micros()
            if (test.lastFrame > 0) {
                test.frames.push((t-test.lastFrame)/1000)
                if (t-test.lastFrame > 16667) test.lateFrames++
            }
            test.lastFrame = t
        }
    }
    function begin(name, duration) {
        label = name
        done = false
        packet = 0
        wheel.halt()
        view.cancelFlick()
        view.contentY = 500
        startY = view.contentY
        point = view.mapToItem(null, view.width/2, 300)
        expected = 0
        mismatches = 0
        maxError = 0
        lateFrames = 0
        gaps = []
        frames = []
        dispatch = []
        last = 0
        lastFrame = 0
        measuring = duration > 0
        num = duration
        started = Clock.micros()
        send(0, Qt.ScrollBegin)
        events.interval = measuring ? 8 : 25
        events.start()
    }
    Timer {
        id: events
        repeat: true
        onTriggered: {
            if (measuring) {
                const dy = packet%2 === 0 ? -5 : -3
                send(packet < num/2 ? dy : -dy, Qt.ScrollUpdate)
                packet++
                if (packet !== num) return
                measuring = false
                console.warn("TIMING", JSON.stringify({name:label, updates:num, ms:(Clock.micros()-started)/1000, mismatches:mismatches, maxError:maxError, lateFrames:lateFrames, expected:expected, travel:view.contentY-startY, dispatch:stats(dispatch), interval:stats(gaps), frames:stats(frames)}))
                send(0, Qt.ScrollEnd)
                events.stop()
                done = true
                return
            }
            const deltas = [-4,-8,-10,-10,-12,-10,-8,-6,-4,-3,-2,-1]
            if (packet < deltas.length) {
                send(deltas[packet], packet < 4 ? Qt.ScrollUpdate : Qt.ScrollMomentum)
            } else if (packet === 12) {
                send(0, Qt.ScrollEnd)
                endY = view.contentY
                console.warn("PAUSE", label, "end", endY-startY, "samples", wheel.samples.length)
            } else if (packet === 14) {
                touchY = view.contentY
                if (label.includes("touch")) send(0, Qt.ScrollBegin)
                if (label.includes("stationary")) send(0, Qt.ScrollUpdate)
                if (label.includes("move")) send(-1, Qt.ScrollUpdate)
                console.warn("PAUSE", label, "contact", touchY-endY, "immediate", view.contentY-touchY)
            } else if (packet === 26) {
                console.warn("PAUSE", label, "after300ms", view.contentY-touchY, "extra", view.contentY-endY)
                if (label.includes("touch")) send(0, Qt.ScrollEnd)
                events.stop()
                done = true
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
                settings.appearance.mode = Qt.application.arguments[5]
                test.Window.window.visible = false
                wheel = view.children.find(c => c.touchpadFactor !== undefined)
                settleAt = Clock.micros()+900000
                console.warn("VIEW",view.width,view.height,view.contentHeight,wheel.touchpadFactor,main.screen.refreshRate)
            } },
            { what: "continuous input", until: () => Clock.micros() > settleAt && Theme.motionScale === 1, then: () => begin("continuous",240) },
            { what: "second run", until: () => done, then: () => begin("continuous 2",240) },
            { what: "third run", until: () => done, then: () => begin("continuous 3",240) },
            { what: "no contact", until: () => done, then: () => begin("no contact",0) },
            { what: "touch", until: () => done, then: () => begin("touch",0) },
            { what: "stationary", until: () => done, then: () => begin("touch stationary",0) },
            { what: "movement", until: () => done, then: () => begin("touch move",0) },
            { what: "reduced motion", until: () => done, then: () => settings.appearance.motion = "reduced" },
            { what: "reduced touch", until: () => Theme.motionScale === 0, then: () => begin("reduced touch",0) },
            { what: "done", until: () => done, then: () => {
                console.warn("TIMING DONE")
                main.contentItem.grabToImage(result => {result.saveToFile(Qt.application.arguments[2]); Qt.exit(0)})
            } }
        ]
    }
}
