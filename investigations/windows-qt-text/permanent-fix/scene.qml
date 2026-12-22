import QtQuick
import Probe 1.0

Rectangle {
    id: root
    width: 800
    height: 470
    color: "#222222"
    function start() { flight.start() }
    property var samples: [
      ["Geist", "Drafts Inbox 0123", 12],
      ["Geist", "Drafts Inbox 0123", 13],
      ["Geist", "Drafts Inbox 0123", 20],
      ["Segoe UI", "Segoe UI — Café fi ffi", 13],
      ["Arial", "Arial — detail", 13],
      ["Times New Roman", "Times — office", 14],
      ["Consolas", "Consolas 0123456789", 13],
      ["Geist", "العربية עברית हिन्दी 日本語 中文 한글", 14],
      ["Segoe UI Emoji", "😊 👍🏽 ♥️ 👨‍👩‍👧‍👦", 20],
      ["Geist", "Text with emoji 😊", 14]
    ]
    Repeater {
        model: isBench ? 0 : root.samples.length
        Item {
            id: row
            required property int index
            x: 0; y: 9 + index * 44; width: root.width; height: 44
            Rectangle { width: parent.width / 2; height: parent.height; color: "#222222" }
            Rectangle { x: parent.width / 2; width: parent.width / 2; height: parent.height; color: "#eeeeee" }
            Repeater {
                model: 2
                NativeText {
                    required property int index
                    readonly property var sample: root.samples[row.index]
                    // Parent is the sample Item.
                    x: index * 400 + 9; y: 7; width: 382; height: 34
                    text: sample[1]
                    font.family: sample[0]; font.pixelSize: sample[2]
                    ink: index === 0 ? "#f3f3f3" : "#1b1b1b"
                }
            }
        }
    }
    ListView {
        id: list
        visible: isBench
        anchors.fill: parent
        clip: true
        reuseItems: true
        model: isBench ? 10000 : 0
        delegate: Item {
            id: listRow
            required property int index
            width: ListView.view.width
            height: 24
            Repeater {
                model: 4
                NativeText {
                    required property int index
                    x: index * 190; width: 185; height: 24
                    text: "Draft " + listRow.index + " · " + ["Geist","Segoe UI","Arial","Consolas"][index]
                    font.family: ["Geist","Segoe UI","Arial","Consolas"][index]
                    font.pixelSize: 13
                    ink: "#f3f3f3"
                }
            }
        }
        NumberAnimation on contentY {
            id: flight
            from: 0; to: 100000
            duration: 5000; running: false
        }
    }
}
