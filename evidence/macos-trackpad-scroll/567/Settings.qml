// motion: measure actual macOS scroll input and post-momentum travel
import QtQuick
import Hyperbox
import Hyperbox.Ui
import "../../../crates/ui/tests/support"

Item {
    id: test
    Main { id: main; width: 1280; height: 580 }
    readonly property bool busy: driver.busy
    readonly property int timeout: 30000
    property var view: null
    property bool done: false
    property real settleAt: 0
    property int packet: 0
    property int clock: 1000
    property real start: 0
    property real endedAt: 0
    property string label: "Appearance"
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
    function save() {
        const item = label.startsWith("Appearance") ? main.contentItem : test
        const file = Qt.application.arguments[2].replace(".png", "-" + label.replace(/ /g, "-") + ".png")
        item.grabToImage(result => { if (!result.saveToFile(file)) console.error("SAVE FAILED", file) })
    }
    function send(dy, phase) {
        const p = view.mapToItem(null, view.width / 2, Math.min(view.height / 2, 200))
        clock += 25
        WheelInput.sendAt(p.x, p.y, 0, dy, 0, 2 * dy, phase, true, Qt.NoModifier, clock)
    }
    function measure(name) {
        label = name
        packet = 0
        done = false
        view.contentY = view.originY - view.topMargin
        start = view.contentY
        console.warn("PROBE", label, "range", view.contentHeight - view.height, "motion", Theme.motionScale, "smooth", Theme.smoothScrolling)
        send(0, Qt.ScrollBegin)
        events.start()
    }
    Timer {
        id: events
        interval: 25
        repeat: true
        onTriggered: {
            const updates = [-4, -8, -10, -10]
            const momentum = [-12, -10, -8, -6, -4, -3, -2, -1]
            if (packet < updates.length) {
                send(updates[packet], Qt.ScrollUpdate)
                if (packet === updates.length - 1) { console.warn("PROBE", label, "input=32", "travel=" + (view.contentY-test.start)); save() }
            } else if (packet < updates.length + momentum.length) {
                send(momentum[packet-updates.length], Qt.ScrollMomentum)
                if (packet === updates.length + momentum.length - 1) console.warn("PROBE", label, "momentum=46", "travel=" + (view.contentY-test.start))
            } else if (packet === updates.length + momentum.length) {
                send(0, Qt.ScrollEnd)
                endedAt = view.contentY
                console.warn("PROBE", label, "ScrollEnd", "travel=" + (endedAt-test.start))
            } else {
                const elapsed = (packet-updates.length-momentum.length)*25
                if (elapsed === 100 || elapsed === 250 || elapsed === 500 || elapsed === 1000) console.warn("PROBE", label, "afterEnd=" + elapsed, "extra=" + (view.contentY-endedAt))
                if (elapsed >= 1000) { done = true; events.stop() }
            }
            packet++
        }
    }
    property var settings: null
    StepDriver {
        id: driver
        windows: [main]
        timeout: 7000
        steps: [
            { what: "mail loaded", until: () => main.visible && JSON.parse(MailService.accountsJson).length > 0, then: () => main.openSettingsSection("Appearance") },
            { what: "Appearance visible", until: () => {
                settings = find(main.contentItem, c => c.pages !== undefined && c.appearance !== undefined)
                view = find(main.contentItem, c => c.title === "Appearance" && c.flickable !== undefined && c.width > 200)?.flickable ?? null
                return view && view.contentHeight-view.height > 200
            }, then: () => {
                console.warn("PROBE settings found", view.width, view.height)
                settings.appearance.mode = Qt.application.arguments[5]
                settings.appearance.theme = "hyperbox"
                settings.appearance.motion = "full"
                settleAt = Date.now() + 600
                test.Window.window.visible = false
            } },
            { what: "full motion", until: () => Theme.motionScale === 1 && Date.now() >= settleAt, then: () => measure("Appearance full motion") },
            { what: "smooth scrolling off", until: () => done, layout: false, then: () => {
                settings.appearance.smoothScrolling = false
                measure("Appearance smooth off")
            } },
            { what: "reduced motion", until: () => done, layout: false, then: () => settings.appearance.motion = "reduced" },
            { what: "reduced applied", until: () => Theme.motionScale === 0, then: () => measure("Appearance reduced motion") },
            { what: "finish", until: () => done, layout: false, then: () => {
                console.warn("PROBE DONE")
                main.contentItem.grabToImage(result => { result.saveToFile(Qt.application.arguments[2]); Qt.exit(0) })
            } }
        ]
    }
}
