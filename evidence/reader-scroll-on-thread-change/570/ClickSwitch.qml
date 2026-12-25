import QtQuick
import Hyperbox
import Hyperbox.Ui
import "../../../crates/ui/tests/support"

Item {
    id: test
    readonly property bool busy: true
    readonly property int timeout: 30000
    readonly property var reader: shell?.readerPane.flickable
    readonly property var scroller: reader?.children.find(c => c.touchpadFactor !== undefined)
    readonly property string output: Qt.application.arguments[2]
    readonly property bool film: output.includes("film-")
    readonly property bool reduced: output.includes("reduced-")
    readonly property bool late: output.includes("late-")
    readonly property int runs: film ? 1 : 3
    property int first: -1
    property int second: -1
    property int run: 0
    property int tick: 0
    property int frames: 0
    property int samples: 0
    property real started: 0
    property real switched: 0
    property real initialY: 0
    property real shownY: 0
    property real switchY: 0
    property real endY: 0
    property real maxTravel: 0
    property real inputY: 0
    property bool ended: false
    property bool recording: false
    property bool pending: false
    property string phase: "First email"
    property int clock: 1000
    Main { id: main; width: 1280; height: 600 }
    readonly property var shell: main.contentItem.children[0].children.find(c => c.item?.compose)?.item
    function select(row) {
        const view = shell.listPane.listView
        const item = view.itemAtIndex(row)
        const p = item.mapToItem(null, item.width * 0.55, item.height / 2)
        WheelInput.click(p.x, p.y, Qt.LeftButton)
    }

    function rows() {
        let result = []
        for (let i = 0; i < shell.threads.threadCount; i++)
            if (shell.threads.data(shell.threads.index(i, 0), 258) === "Your weekly digest") result.push(i)
        return result
    }
    function shown(index) {
        return shell.threadShown === shell.threads.threadId(index) && reader.contentHeight > reader.height + 100
    }
    function send(dy, phase) {
        const p = reader.mapToItem(null, reader.width / 2, 160)
        clock += 20
        WheelInput.sendAt(p.x, p.y, 0, dy, 0, 2 * dy, phase, true, Qt.NoModifier, clock)
    }
    function enterFirst() {
        shell.listPane.currentIndex = first
        ended = false
        phase = "First email"
    }
    function begin() {
        tick = 0
        maxTravel = 0
        inputY = 0
        started = Clock.micros()
        recording = film
        stream.start()
    }
    function endStream() {
        if (late) {
            send(-8, Qt.ScrollMomentum)
            inputY = reader.contentY - shownY
        }
        send(0, Qt.ScrollEnd)
        endY = reader.contentY
        phase = late ? "Late momentum and ScrollEnd" : "Delayed ScrollEnd"
        ended = true
    }
    Connections {
        target: reader ?? null
        function onContentYChanged() {
            if (test.ended) test.maxTravel = Math.max(test.maxTravel, Math.abs(reader.contentY - test.shownY))
        }
    }
    Timer {
        id: stream
        interval: 25
        repeat: true
        onTriggered: {
            const offset = tick++ - (film ? 16 : 0)
            if (offset < 0) return
            if (offset === 0) {
                send(0, Qt.ScrollBegin)
                phase = "Finger input"
            } else if (offset <= 4) {
                const delta = [-12, -14, -16, -12][offset - 1]
                if (offset > 2) phase = "Momentum"
                send(delta, offset <= 2 ? Qt.ScrollUpdate : Qt.ScrollMomentum)
            } else {
                stop()
                const before = reader.contentY
                select(second)
                switched = Clock.micros()
                samples = scroller.samples.length
                switchY = reader.contentY
                phase = "Second email"
                console.warn("SWITCH", "before", before, "after", switchY, "samples", samples)
                if (!late) endStream()
            }
        }
    }
    Timer {
        interval: 23
        repeat: true
        running: recording
        onTriggered: {
            if (pending) return
            pending = true
            const elapsed = Math.round((Clock.micros() - started) / 1000)
            const name = output.replace(/[^/]+$/, "") + "frame-" + String(frames++).padStart(4, "0") + "-" + elapsed + ".png"
            test.grabToImage(r => { r.saveToFile(name); pending = false }, Qt.size(960, 360))
        }
    }
    Rectangle {
        visible: film
        z: 200
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        color: "#18181b"
        width: label.implicitWidth + 30
        height: label.implicitHeight + 16
        Text {
            id: label
            anchors.centerIn: parent
            color: "white"
            font.pixelSize: 18
            text: phase + "    •    Reader " + (reader?.contentY ?? 0).toFixed(1) + " pt"
        }
    }
    StepDriver {
        id: driver
        windows: [main]
        timeout: 6000
        interval: 20
        steps: [
            { what: "two long messages", until: () => main.active && shell && rows().length >= 2, then: () => {
                Theme.motionScale = reduced ? 0 : 1
                const all = rows()
                first = all[0]
                shell.listPane.listView.positionViewAtIndex(first, ListView.Center)
                second = all[1]
                shell.listPane.currentIndex = second
                test.Window.window.visible = false
            } },
            { what: "destination ready", until: () => shown(second), then: () => enterFirst() },
            { what: "first ready", until: () => shown(first), then: () => shell.listPane.currentIndex = second },
            { what: "control", until: () => shown(second), then: () => {
                initialY = reader.contentY
                enterFirst()
            } },
            ...[].concat(...Array.from({length: runs}, (_, index) => [
                { what: "the first email", until: () => shown(first), then: () => begin() },
                { what: "the next email", until: () => switched > 0 && shown(second), layout: false, then: () => {
                    shownY = reader.contentY
                    if (late) endStream()
                } },
                { what: "one second without input", until: () => ended && Clock.micros() - switched >= 1000000,
                  layout: false, then: () => {
                    recording = false
                    console.warn("RESULT", JSON.stringify({
                        run: index+1, reduced, late, initialY, switchY, shownY, samples,
                        inputY, endY, finalY:reader.contentY, maxTravel, frames,
                        duration: Math.round((Clock.micros()-started)/1000)
                    }))
                    switched = 0
                    if (index+1 < runs) enterFirst()
                    else main.contentItem.grabToImage(r => { r.saveToFile(output); Qt.exit(0) })
                } }
            ]))
        ]
    }
}
