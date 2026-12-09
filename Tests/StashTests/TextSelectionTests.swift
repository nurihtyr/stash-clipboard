import AppKit
import Testing
@testable import Stash

// Seçilebilir metindeki seçimi panoya kopyalama. Gönderen görünüm
// `SelectionSenderView` (Services sözleşmesinin sahtesi), pano da sahte:
// gerçek panoya dokunulmuyor.

@MainActor
private func makeWindow(_ content: NSView) -> NSWindow {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 100),
                          styleMask: [.borderless], backing: .buffered, defer: false)
    window.contentView = content
    return window
}

/// Gerçek panoya dokunmayan, işi bitince yok edilen pano.
@MainActor
private func withPasteboard(_ body: (NSPasteboard) throws -> Void) rethrows {
    let pasteboard = NSPasteboard(name: .init("stash-text-selection-\(UUID().uuidString)"))
    defer { pasteboard.releaseGlobally() }
    try body(pasteboard)
}

@MainActor
@Test func theTextSelectionIsCopiedToThePasteboard() {
    let sender = SelectionSenderView()
    sender.selectedText = "preview"
    let window = makeWindow(sender)
    withPasteboard { pasteboard in
        #expect(window.copyTextSelection(to: pasteboard))
        #expect(pasteboard.string(forType: .string) == "preview")
    }
}

@MainActor
@Test func withNothingSelectedNothingIsCopied() {
    // Kopyalanabilir seçim yoksa pano olduğu gibi kalmalı: çağıran bu false'ya
    // bakarak seçili kartın tamamını kopyalıyor. Panoya yarım bir şey
    // yazılmış olsaydı kullanıcı yanlışlıkla onu yapıştırırdı.
    let sender = SelectionSenderView()
    let window = makeWindow(sender)
    withPasteboard { pasteboard in
        pasteboard.setString("untouched", forType: .string)
        #expect(!window.copyTextSelection(to: pasteboard))
        #expect(sender.writesTo.isEmpty)
        #expect(pasteboard.string(forType: .string) == "untouched")
    }
}

@MainActor
@Test func aWindowWithoutSelectableTextHasNothingToCopy() {
    let window = makeWindow(PlainView())
    withPasteboard { pasteboard in
        #expect(!window.copyTextSelection(to: pasteboard))
        #expect(pasteboard.types?.isEmpty ?? true)
    }
}

@MainActor
@Test func theViewHoldingKeyboardFocusWinsWhenTwoTextsHaveASelection() {
    // İki kartta birden seçim kalabilir (birinde sürükleyip öbüründe
    // sürüklemek). Kopyalanan soldaki değil, en son dokunulan.
    let container = PlainView()
    let left = SelectionSenderView()
    let right = SelectionSenderView()
    left.selectedText = "left"
    right.selectedText = "right"
    container.addSubview(left)
    container.addSubview(right)
    let window = makeWindow(container)
    #expect(window.makeFirstResponder(right))

    withPasteboard { pasteboard in
        #expect(window.copyTextSelection(to: pasteboard))
        #expect(pasteboard.string(forType: .string) == "right")
        #expect(right.writesTo.count == 1)
        #expect(left.writesTo.isEmpty) // sağdaki yazdı, soldaki hiç sorulmadı
    }
}
