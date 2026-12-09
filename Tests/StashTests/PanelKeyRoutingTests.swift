import AppKit
import StashCore
import Testing
@testable import Stash

// İki panelin tuş yönlendirmesi. `KeySwallowingView`, kart içindeki seçilebilir
// metnin yaptığı şeyin modeli: klavye odağını tutuyor ve tuşları yutuyor.
// Paneller tuşları yanıt zincirine düşmeden ÖNCE aldığı için, seçilebilir
// metin odağı ele geçirse bile şerit yazıyor, önizleme kapanıyor.

/// Klavye odağını tutan ve `keyDown` ile gelen her tuşu yutan görünüm.
@MainActor
private final class KeySwallowingView: NSView {
    var swallowed: [UInt16] = []

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) { swallowed.append(event.keyCode) }
}

@MainActor
private func keyEvent(_ keyCode: UInt16, _ modifiers: NSEvent.ModifierFlags = [],
                      in window: NSWindow, characters: String = "") -> NSEvent {
    NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: modifiers,
                     timestamp: 0, windowNumber: window.windowNumber, context: nil,
                     characters: characters, charactersIgnoringModifiers: characters,
                     isARepeat: false, keyCode: keyCode)!
}

// MARK: - Şerit

@MainActor
@Test func stripKeysAreRoutedBeforeTheResponderChain() throws {
    let view = KeySwallowingView(frame: NSRect(x: 0, y: 0, width: 800, height: 300))
    let panel = StripPanel(contentView: view)
    #expect(panel.makeFirstResponder(view))
    var seen: [UInt16] = []
    panel.onKey = { seen.append($0.keyCode); return true }

    panel.sendEvent(keyEvent(0, in: panel, characters: "a"))

    #expect(seen == [0])
    #expect(view.swallowed.isEmpty)
}

@MainActor
@Test func unhandledStripKeysStillReachTheResponderChain() throws {
    let view = KeySwallowingView(frame: NSRect(x: 0, y: 0, width: 800, height: 300))
    let panel = StripPanel(contentView: view)
    #expect(panel.makeFirstResponder(view))
    panel.onKey = { _ in false }

    panel.sendEvent(keyEvent(0, in: panel, characters: "a"))

    #expect(view.swallowed == [0])
}

/// Sağ tıkı kaydeden görünüm.
@MainActor
private final class RightClickRecordingView: NSView {
    private(set) var rightClicks: [NSPoint] = []

    override func rightMouseDown(with event: NSEvent) {
        rightClicks.append(convert(event.locationInWindow, from: nil))
    }
}

@MainActor
@Test func rightClicksGoToTheRootViewNotTheViewUnderTheCursor() throws {
    // İmlecin altındaki görünüm (seçilebilir metin) kendi menüsünü öne
    // çıkarırdı; kartın menüsü kök görünümün elinde, o yüzden olay ona gidiyor.
    let root = RightClickRecordingView(frame: NSRect(x: 0, y: 0, width: 800, height: 300))
    let under = RightClickRecordingView(frame: NSRect(x: 100, y: 100, width: 200, height: 100))
    root.addSubview(under)
    let panel = StripPanel(contentView: root)
    let event = NSEvent.mouseEvent(with: .rightMouseDown, location: NSPoint(x: 150, y: 150),
                                   modifierFlags: [], timestamp: 0, windowNumber: panel.windowNumber,
                                   context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!

    panel.sendEvent(event)

    #expect(root.rightClicks == [NSPoint(x: 150, y: 150)])
    #expect(under.rightClicks.isEmpty)
}

// MARK: - Önizleme

@MainActor
@Test func previewKeysAreRoutedBeforeTheResponderChain() throws {
    let view = KeySwallowingView(frame: NSRect(x: 0, y: 0, width: 800, height: 300))
    let panel = PreviewPanel(contentView: view)
    #expect(panel.makeFirstResponder(view))
    var commands: [PreviewCommand] = []
    panel.onCommand = { commands.append($0) }

    // Esc ve Space kapatır; ⌘C seçim yokken komut olarak iletilir.
    panel.sendEvent(keyEvent(53, in: panel))
    panel.sendEvent(keyEvent(49, in: panel, characters: " "))
    panel.sendEvent(keyEvent(8, [.command], in: panel, characters: "c"))

    #expect(commands == [.close, .close, .copy])
    #expect(view.swallowed.isEmpty)
}

@MainActor
@Test func commandCCopiesTheTextSelectionAndReportsNoCommand() throws {
    // Seçim varken ⌘C kartın tamamını değil SEÇİMİ kopyalar; komut iletilmez,
    // yoksa çağıran üstüne kartın tamamını da kopyalardı.
    let text = SelectionSenderView()
    text.selectedText = "preview"
    let pasteboard = NSPasteboard(name: .init("stash-panel-keys-\(UUID().uuidString)"))
    defer { pasteboard.releaseGlobally() }
    let panel = PreviewPanel(contentView: text, selectionPasteboard: pasteboard)
    var commands: [PreviewCommand] = []
    panel.onCommand = { commands.append($0) }

    panel.sendEvent(keyEvent(8, [.command], in: panel, characters: "c"))

    #expect(pasteboard.string(forType: .string) == "preview")
    #expect(commands.isEmpty)
}

@MainActor
@Test func unmappedPreviewKeysReachTheResponderChain() throws {
    let view = KeySwallowingView(frame: NSRect(x: 0, y: 0, width: 800, height: 300))
    let panel = PreviewPanel(contentView: view)
    #expect(panel.makeFirstResponder(view))
    var commands: [PreviewCommand] = []
    panel.onCommand = { commands.append($0) }

    panel.sendEvent(keyEvent(0, in: panel, characters: "a"))

    #expect(commands.isEmpty)
    #expect(view.swallowed == [0])
}
