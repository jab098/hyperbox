// motion: measure the real scroll input and rebound
import QtQuick
import Hyperbox
import Hyperbox.Ui
import "../../../crates/ui/tests/support"

Item {
    id: probe
    readonly property bool busy: driver.busy
    readonly property int timeout: 60000
    property var testedView: null
    property string label: ""
    property real sign: 1
    property real start: 0
    property real releaseAt: 0
    property real atEnd: 0
    property real started: 0
    property real settleAt: 0
    property int packet: 0
    property int clock: 1000
    property bool done: false
    property bool boundary: false
    property var values: []
    property int phaseUpdate: Qt.ScrollUpdate
    property int phaseMomentum: Qt.ScrollMomentum

    Item {
        width: 1280
        height: 520
        AppShell { id: shell; anchors.fill: parent }
    }
    readonly property var list: shell.listPane.listView
    readonly property var reader: shell.readerPane.flickable

    function maxY(view) {
        return Math.max(view.originY - view.topMargin, view.originY + view.contentHeight + view.bottomMargin - view.height)
    }
    function minY(view) { return view.originY - view.topMargin }
    function stretch(view) { return view.contentItem.transform[0]?.y ?? 0 }
    function scroller(view) { return view.children.find(c => c.touchpadFactor !== undefined) }
    function send(view, dy, phase) {
        const p = view.mapToItem(null, view.width / 2, Math.min(view.height / 2, 200))
        clock += 40
        WheelInput.sendAt(p.x, p.y, 0, dy, 0, 2 * dy, phase, true, Qt.NoModifier, clock)
    }
    property int frame: 0
    property int total: 0
    property bool capturing: false
    property string folder: Qt.application.arguments[2].replace(/[^/]+$/, "")
    function begin(view, name, direction, atBoundary) {
        Theme.motionScale = 0
        testedView = view
        label = name.replace(" middle", "")
        view.contentY = minY(view) + 20
        start = view.contentY
        console.warn("PROBE", label, "start", start, "origin", view.originY, "range", maxY(view)-minY(view))
        frame = 0
        total = 0
        done = false
        send(view, 0, Qt.ScrollBegin)
        events.start()
    }
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: text.implicitWidth + 24
        height: text.implicitHeight + 16
        color: "#191922"
        z: 100
        Text {
            id: text
            anchors.centerIn: parent
            color: "white"
            font.pixelSize: 16
            text: probe.label + "  •  Qt input " + probe.total + " pt  •  Travel " + (probe.testedView ? Math.round(probe.testedView.contentY - probe.start) : 0) + " pt"
        }
    }
    Timer {
        id: events
        repeat: true
        interval: 40
        onTriggered: {
            if (capturing) return
            if (frame >= 12 && frame < 32) {
                const dy = [-4,-8,-10,-10][(frame-12)%4]
                total -= dy
                send(testedView, dy, Qt.ScrollUpdate)
            }
            if (frame === 32) {
                send(testedView, 0, Qt.ScrollEnd)
                console.warn("PROBE", label, "input=" + total, "travel=" + (testedView.contentY-probe.start))
            }
            capturing = true
            const filename = folder + label.replace(/ /g, "-") + "-" + String(frame).padStart(4, "0") + ".png"
            probe.grabToImage(result => {
                if (!result.saveToFile(filename)) console.error("SAVE FAILED", filename)
                capturing = false
                frame++
                if (frame === 55) {
                    events.stop()
                    done = true
                }
            })
        }
    }
    function row(subject) {
        for (let i = 0; i < shell.threads.threadCount; i++)
            if (shell.threads.data(shell.threads.index(i, 0), 0x0100 + 2) === subject) return i
        return -1
    }
    function find(item, predicate) {
        for (const c of item.children) {
            if (predicate(c)) return c
            const found = find(c, predicate)
            if (found) return found
        }
        return null
    }
    StepDriver {
        id: driver
        timeout: 20000
        steps: [
            { what: "inbox ready", until: () => list.count > 20 && row("Your weekly digest") >= 0, then: () => {
                Theme.motionScale = 0
                console.warn("PROBE inbox count", list.count, "range", maxY(list)-minY(list))
                begin(list, "Inbox list middle", -1, false)
            } },
            { what: "inbox measurement", until: () => done, layout: false, then: () => {
                let ids = []
                const digest = row("Your weekly digest")
                ids.push(shell.threads.threadId(digest))
                for (let i = 0; i < 25; i++) if (i !== digest) ids.push(shell.threads.threadId(i))
                for (const id of ids) shell.threads.archive(id)
                console.warn("PROBE queued archive", ids.length)
            } },
            { what: "open archive", until: () => list.count > 0 && list.count < 64, then: () => { shell.go(-1, "archive", "") } },
            { what: "archive ready", until: () => shell.mailbox === "archive" && list.count >= 25 && maxY(list)-minY(list) > 180, then: () => {
                console.warn("PROBE archive count", list.count, "range", maxY(list)-minY(list))
                settleAt = Date.now() + 500
                list.positionViewAtBeginning()
                list.forceLayout()
            } },
            { what: "archive settled", until: () => Date.now() >= settleAt && !list.moving && list.height > 0, then: () => {
                list.positionViewAtBeginning()
                list.forceLayout()
                begin(list, "Archive list middle", -1, false)
            } },
            { what: "select long HTML mail", until: () => done && row("Your weekly digest") >= 0, layout: false, then: () => {
                shell.listPane.currentIndex = row("Your weekly digest")
            } },
            { what: "reader ready", until: () => shell.thread?.subject === "Your weekly digest" && reader.contentHeight > reader.height + 250, then: () => {
                console.warn("PROBE reader range", maxY(reader)-minY(reader))
                begin(reader, "Archive message middle", -1, false)
            } },
            { what: "finished", until: () => done, layout: false, then: () => console.warn("PROBE DONE") }
        ]
    }
}
