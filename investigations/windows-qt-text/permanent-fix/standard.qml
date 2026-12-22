import QtQuick

Rectangle {
    id: root
    width: 800; height: 470; color: "#222222"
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
      ["Segoe UI Emoji", "😊 👍🏽 ♥️ 👨‍👩‍👧‍👦", 20]
    ]
    Repeater {
        model: isBench ? 0 : root.samples.length
        Item {
            id: row
            required property int index
            y: 4 + index * 42
            width: root.width; height: 42
            Rectangle { width: 400; height: 42; color: "#222222" }
            Rectangle { x: 400; width: 400; height: 42; color: "#eeeeee" }
            Repeater {
                model: 2
                Text {
                    required property int index
                    x: index * 400 + 9; y: 7
                    renderType: Text.NativeRendering
                    text: root.samples[row.index][1]
                    font.family: root.samples[row.index][0]
                    font.pixelSize: root.samples[row.index][2]
                    color: index === 0 ? "#f3f3f3" : "#1b1b1b"
                }
            }
        }
    }
    TextInput {
        visible: !isBench
        x: 10; y: 386; width: 370; height: 30
        text: "Selected text — email@example.com"; font.family: "Geist"; font.pixelSize: 14; color: "#f3f3f3"
        renderType: Text.NativeRendering; selectionColor: "#38548c"; selectedTextColor: "#f3f3f3"
        cursorVisible: false
        Component.onCompleted: select(0, 13)
    }
    TextEdit {
        visible: !isBench
        x: 10; y: 425; width: 370; height: 35
        text: "<b>Rich</b> text and <i>editing</i> 😊"; textFormat: TextEdit.RichText
        font.family: "Geist"; font.pixelSize: 14; color: "#f3f3f3"; renderType: Text.NativeRendering
        cursorVisible: false
    }
    ListView {
        id: list
        visible: isBench
        anchors.fill: parent; clip: true; reuseItems: true
        model: isBench ? 10000 : 0
        delegate: Item {
            id: listRow
            required property int index
            width: ListView.view.width; height: 24
            Repeater {
                model: 4
                Text {
                    required property int index
                    x: index * 190; width: 185; height: 24
                    text: "Draft " + listRow.index + " · " + ["Geist","Segoe UI","Arial","Consolas"][index]
                    font.family: ["Geist","Segoe UI","Arial","Consolas"][index]
                    font.pixelSize: 13; color: "#f3f3f3"; renderType: Text.NativeRendering
                }
            }
        }
        NumberAnimation on contentY {
            id: flight; from: 0; to: 100000; duration: 5000; running: false
        }
    }
}
