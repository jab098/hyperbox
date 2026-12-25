// motion: measure scroll input on the actual calendar and sidebar
import QtQuick
import Hyperbox
import Hyperbox.Ui
import "../../../crates/ui/tests/support"

Item {
    id: test
    readonly property bool busy: driver.busy
    readonly property int timeout: 25000
    property bool calendarVisible: true
    property var view: null
    property bool done: false
    property int packet: 0
    property int clock: 1000
    property real start: 0
    property real endY: 0
    property string label: ""
    CalendarWeekPage { id: week; anchors.fill: parent; visible: test.calendarVisible }
    AppShell { id: shell; anchors.fill: parent; visible: !test.calendarVisible }

    function find(item, predicate) {
        if (!item) return null
        if (item.visible && predicate(item)) return item
        for (const c of item.children) {
            if (!c.visible) continue
            const found = find(c, predicate)
            if (found) return found
        }
        return null
    }
    function getWheel(item) {
        return find(item, c => c.touchpadFactor !== undefined && c.flickable.contentHeight-c.flickable.height > 250)
    }
    function save() {
        const item = test
        const file = Qt.application.arguments[2].replace(".png", "-" + label.replace(/ /g, "-") + ".png")
        item.grabToImage(result => { if (!result.saveToFile(file)) console.error("SAVE FAILED", file) })
    }
    function send(dy, phase) {
        const p = view.mapToItem(null, view.width / 2, Math.min(view.height / 2, 140))
        clock += 25
        WheelInput.sendAt(p.x, p.y, 0, dy, 0, 2*dy, phase, true, Qt.NoModifier, clock)
    }
    function measure(name, wheel) {
        label = name
        view = wheel.flickable
        packet = 0
        done = false
        view.contentY = view.originY - view.topMargin + 15
        start = view.contentY
        console.warn("PROBE", label, "range", view.contentHeight - view.height, "type", String(view), "start", start)
        send(0, Qt.ScrollBegin)
        events.start()
    }
    Timer {
        id: events
        interval: 25
        repeat: true
        onTriggered: {
            const updates = [-4,-8,-10,-10]
            const momentum = [-12,-10,-8,-6,-4,-3,-2,-1]
            if (packet < updates.length) {
                send(updates[packet], Qt.ScrollUpdate)
                if (packet === updates.length-1) { console.warn("PROBE", label, "input=32", "travel=" + (view.contentY-test.start)); save() }
            } else if (packet < updates.length + momentum.length) {
                send(momentum[packet-updates.length], Qt.ScrollMomentum)
                if (packet === updates.length+momentum.length-1) console.warn("PROBE", label, "momentum=46", "travel=" + (view.contentY-test.start))
            } else if (packet === updates.length + momentum.length) {
                send(0, Qt.ScrollEnd)
                endY = view.contentY
                console.warn("PROBE", label, "end", "travel=" + (endY-test.start))
            } else {
                const elapsed = (packet-updates.length-momentum.length)*25
                if (elapsed === 100 || elapsed === 250 || elapsed === 500 || elapsed === 1000) console.warn("PROBE", label, "afterEnd=" + elapsed, "extra=" + (view.contentY-endY))
                if (elapsed >= 1000) { done = true; events.stop() }
            }
            packet++
        }
    }

    property var range: null
    property var sidebar: null
    StepDriver {
        id: driver
        timeout: 6000
        steps: [
            { what: "calendar's day/week view ready", until: () => {
                range = find(week, i => i.rangesRequested !== undefined && i.daysRequested !== undefined)
                return range && range.front && !range.moving && getWheel(range.front)
            }, then: () => {
                Theme.motionScale = 1
                measure("Calendar week hours", getWheel(range.front))
            } },
            { what: "mail opens with accounts expanded", until: () => done, layout: false, then: () => {
                calendarVisible = false
                for (const account of shell.nav.accounts) shell.setOpen(account.id, true)
            } },
            { what: "sidebar ready", until: () => {
                sidebar = find(shell, c => String(c).startsWith("Sidebar_QMLTYPE"))
                return sidebar && getWheel(sidebar)
            }, then: () => measure("Mailbox sidebar", getWheel(sidebar)) },
            { what: "done", until: () => done, layout: false, then: () => console.warn("PROBE DONE") }
        ]
    }
}
