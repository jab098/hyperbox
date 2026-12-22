// motion: check whether a scroll ending in the previous message starts a glide in the next
import QtQuick
import Hyperbox
import Hyperbox.Ui
import "../../crates/ui/tests/support"

Item {
    id: probe
    readonly property bool busy: driver.busy
    readonly property int timeout: 20000
    Item {
        width: 1280
        height: 480
        AppShell { id: shell; anchors.fill: parent }
    }
    readonly property var reader: shell.readerPane.flickable
    property int first: -1
    property int second: -1
    property real firstId: -1
    property real secondId: -1
    property real switchedY: 0
    property real switchedAt: 0
    property int clock: 1000
    property int packet: 0
    property bool streamDone: false
    property real controlY: 0
    Timer {
        id: stream
        interval: 25
        repeat: true
        onTriggered: {
            const values = [-12,-14,-16,-12]
            if (packet < values.length) {
                send(values[packet], packet < 2 ? Qt.ScrollUpdate : Qt.ScrollMomentum)
                packet++
                return
            }
            console.warn("PROBE previous message before switch", "y=" + reader.contentY, "samples=" + scroller().samples.length)
            shell.listPane.currentIndex = second
            switchedAt = Date.now()
            console.warn("PROBE current after switch", shell.currentThread === secondId, "samples=" + scroller().samples.length, "y=" + reader.contentY)
            // Diagnostic control only: remove stale samples between threads.
            scroller().samples = []
            scroller().carried = null
            send(0, Qt.ScrollEnd)
            streamDone = true
            stop()
        }
    }

    function send(dy, phase) {
        const p = reader.mapToItem(null, reader.width/2, Math.min(reader.height/2, 160))
        clock += 20
        WheelInput.sendAt(p.x, p.y, 0, dy, 0, 2*dy, phase, true, Qt.NoModifier, clock)
    }
    function digestRows() {
        let rows = []
        for (let i = 0; i < shell.threads.threadCount; i++)
            if (shell.threads.data(shell.threads.index(i, 0), 0x0100 + 2) === "Your weekly digest") rows.push(i)
        return rows
    }
    function scroller() { return reader.children.find(c => c.touchpadFactor !== undefined) }
    StepDriver {
        id: driver
        timeout: 7000
        steps: [
            { what: "two long demo reader threads", until: () => digestRows().length >= 2, then: () => {
                Theme.motionScale = 1
                const rows = digestRows()
                first = rows[0]
                second = rows[1]
                firstId = shell.threads.threadId(first)
                secondId = shell.threads.threadId(second)
                shell.listPane.currentIndex = second
            } },
            { what: "second reader prepared", until: () => shell.threadShown === secondId && reader.contentHeight > reader.height + 300, then: () => shell.listPane.currentIndex = first },
            { what: "first reader prepared", until: () => shell.threadShown === firstId && reader.contentHeight > reader.height + 300, then: () => {
                // Control: selecting the same destination without an old scroll.
                shell.listPane.currentIndex = second
            } },
            { what: "control destination", until: () => shell.threadShown === secondId && reader.contentHeight > reader.height + 300, then: () => {
                controlY = reader.contentY
                console.warn("PROBE control y=" + controlY)
                shell.listPane.currentIndex = first
            } },
            { what: "first reader prepared again", until: () => shell.threadShown === firstId && reader.contentHeight > reader.height + 300, then: () => {
                reader.contentY = reader.originY
                packet = 0
                streamDone = false
                send(0, Qt.ScrollBegin)
                stream.start()
            } },
            { what: "new message shown", until: () => streamDone && shell.threadShown === secondId && reader.contentHeight > reader.height + 300, layout: false, then: () => {
                switchedY = reader.contentY
                console.warn("PROBE newly shown", "y=" + switchedY, "afterSwitch=" + (Date.now()-switchedAt))
            } },
            { what: "no touch events for one second", until: () => Date.now()-switchedAt > 1000, layout: false, then: () => {
                console.warn("PROBE new message after old ScrollEnd", "y=" + reader.contentY, "extra=" + (reader.contentY-switchedY), "vsControl=" + (reader.contentY-controlY), "at=" + (Date.now()-switchedAt))
                console.warn("PROBE DONE")
            } }
        ]
    }
}
