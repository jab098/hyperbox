// motion: measure the actual mailbox and reader edge response to a fast pull and momentum
import QtQuick
import Hyperbox
import Hyperbox.Ui
import "../../../crates/ui/tests/support"

Item {
    id: probe
    readonly property bool busy: driver.busy
    readonly property int timeout: 55000
    readonly property var list: shell.listPane.listView
    readonly property var reader: shell.readerPane.flickable
    readonly property string dest: Qt.application.arguments[2].replace(/[^/]+$/, "")
    property var view: null
    property var translation: null
    property var wheel: null
    property string label: ""
    property string phaseName: ""
    property int sign: 1
    property real start: 0
    property int packet: 0
    property int clock: 1000
    property real release: 0
    property real firstMomentum: 0
    property real settled: -1
    property real peak: 0
    property int frame: 0
    property bool done: false
    property real settleAt: 0
    property bool saving: false
    property bool incoming: false
    property bool filming: false
    property var updates: [12,16,20,20,20,20]
    property var tail: [18,16,14,12,10,8,6,4,3,2,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1]
    AppShell { id: shell; anchors.fill: parent }
    function lookup(subject) {
        for (let i = 0; i < shell.threads.threadCount; i++)
            if (shell.threads.data(shell.threads.index(i,0), 0x0100 + 2) === subject) return i
        return -1
    }
    function send(dy, phase) {
        const p = view.mapToItem(null, view.width/2, 200)
        clock += 25
        WheelInput.sendAt(p.x,p.y,0,dy,0,2*dy,phase,true,Qt.NoModifier,clock)
    }
    function prepare(item, name, direction, inFlight = false) {
        view = item
        translation = view.contentItem.transform[0]
        label = name
        sign = direction
        incoming = inFlight
        wheel = view.children.find(c => c.touchpadFactor !== undefined)
        wheel.halt()
        if (view === list) {
            if (sign > 0) list.positionViewAtBeginning()
            else list.positionViewAtEnd()
            list.forceLayout()
        }
        view.contentY = sign > 0 ? wheel.minY() : wheel.maxY()
        if (incoming) view.contentY += sign*120
        done = false
        phaseName = "Ready"
        frame = 0
        packet = 0
        settled = -1
        peak = 0
        release = 0
        firstMomentum = 0
        filming = name === "Inbox-top" || name === "Inbox-bottom"
        start = view.contentY
        console.warn("EDGE START", label, "rows", list.count, "factor", wheel.touchpadFactor, "y", start, "bounds", wheel.minY(), wheel.maxY(), "offset", offset())
        send(0,Qt.ScrollBegin)
        events.start()
    }
    function offset() { return translation ? translation.y : 0 }
    function measure() {
        const t = Clock.micros()
        const y = offset()
        if (firstMomentum && settled < 0 && Math.abs(y) < 0.5) settled = (t-firstMomentum)/1000
        if (firstMomentum) peak = Math.max(peak,Math.abs(y))
    }
    FrameAnimation {
        running: events.running
        onTriggered: probe.measure()
    }
    Timer {
        id: events
        interval: 25
        repeat: true
        onTriggered: {
            if (packet < updates.length) {
                phaseName = "Fingers moving"
                send(sign*updates[packet],Qt.ScrollUpdate)
                if (packet === updates.length-1) {
                    release = Clock.micros()
                    console.warn("EDGE",label,"lift",offset(),"y",view.contentY)
                }
            } else if (packet < updates.length+tail.length) {
                const n = packet-updates.length
                phaseName = "System momentum"
                // Cocoa maps the first momentum packet to ScrollUpdate, then sends ScrollMomentum.
                if (n === 1) firstMomentum = Clock.micros()
                send(sign*tail[n], n === 0 ? Qt.ScrollUpdate : Qt.ScrollMomentum)
                if (n === 1 || n === 5 || n === 10 || n === 20 || n === 39)
                    console.warn("EDGE",label,"momentum",n,"offset",offset(),"held",wheel.stretch,"y",view.contentY,"ms",(Clock.micros()-release)/1000)
            } else if (packet === updates.length+tail.length) {
                phaseName = "ScrollEnd"
                send(0, Qt.ScrollEnd)
                console.warn("EDGE",label,"end",offset(),"y",view.contentY)
            } else if (packet === updates.length+tail.length+20) {
                console.warn("EDGE RESULT",label,"peak",peak,"settledMs",settled,"offset",offset(),"boundError",view.contentY-(sign>0 ? wheel.minY() : wheel.maxY()))
                done = true
                events.stop()
            }
            measure()
            packet++
        }
    }
    Rectangle {
        visible: filming && events.running
        z: 100
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: legend.implicitWidth + 24
        height: legend.implicitHeight + 14
        color: "#18181b"
        Text {
            id: legend
            color: "white"
            font.pixelSize: 16
            anchors.centerIn: parent
            text: probe.label + "   •   " + probe.phaseName + "   •   Edge offset " + Math.abs(probe.offset()).toFixed(1) + " pt"
        }
    }
    Timer {
        interval: 32
        repeat: true
        running: events.running && filming
        onTriggered: {
            if (saving) return
            saving = true
            const file = dest + label + "-" + String(frame++).padStart(4,"0") + ".png"
            probe.grabToImage(result => {
                if (!result.saveToFile(file)) console.error("SAVE FAILED",file)
                saving = false
            },Qt.size(1024,560))
        }
    }
    StepDriver {
        id: driver
        timeout: 25000
        steps: [
            {what:"inbox ready",until:()=>shell.threads.threadCount >= 2000 && list.count > 0, then:()=>{
                console.warn("EDGE INBOX",shell.threads.threadCount,list.count)
            }},
            {what:"load the cached pages",until:()=>{
                if (list.count >= 2000) return true
                shell.threads.loadMoreCached()
                return false
            },then:()=>{
                console.warn("EDGE loaded", list.count,lookup("Your weekly digest"))
                Theme.motionScale = 1
                settleAt = Clock.micros() + 750000
            }},
            {what:"first page settled",until:()=>Clock.micros() >= settleAt,then:()=>{
                prepare(list,"Inbox-top",1)
            }},
            {what:"load the footer",until:()=>done && !saving,then:()=>{
                list.positionViewAtEnd()
                list.forceLayout()
                shell.threads.loadMore()
                settleAt = Clock.micros()+750000
            }},
            {what:"bottom",until:()=>Clock.micros()>settleAt,then:()=>prepare(list,"Inbox-bottom",-1)},
            {what:"top in flight",until:()=>done && !saving,then:()=>prepare(list,"Inbox-arrival",1,true)},
            {what:"long mail",until:()=>done && !saving,then:()=>shell.listPane.currentIndex = lookup("Your weekly digest")},
            {what:"reader ready",until:()=>shell.thread?.subject === "Your weekly digest" && reader.contentHeight > reader.height+250,then:()=>prepare(reader,"Reader-top",1)},
            {what:"reader bottom",until:()=>done && !saving,then:()=>prepare(reader,"Reader-bottom",-1)},
            {what:"done",until:()=>done && !saving,then:()=>console.warn("EDGE DONE")}
        ]
    }
}
