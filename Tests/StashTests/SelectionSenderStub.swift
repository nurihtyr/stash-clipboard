import AppKit

/// "Seçimimi metin olarak verebilirim" diyen görünüm: Services sözleşmesini
/// uygulayan sahte. Gerçek seçilebilir metnin arkasındaki görünüm SwiftUI'nin
/// özel bir sınıfı ve ekran başına bağlı; testler sözleşmenin kendisini bu
/// sahteyle siniyor. Yazdığı pano parametre olarak geldiği için gerçek panoya
/// hiçbir şey gitmiyor.
@MainActor
final class SelectionSenderView: NSView {
    var selectedText: String? = nil
    private(set) var writesTo: [NSPasteboard] = []

    override func validRequestor(forSendType sendType: NSPasteboard.PasteboardType?,
                                 returnType: NSPasteboard.PasteboardType?) -> Any? {
        // Seçim yokken "verebilirim" demiyor: gerçek metin görünümü seçim
        // yokken nil döndürüyor.
        guard sendType == .string, selectedText != nil else { return nil }
        return self
    }

    // Biçimsel sözleşme: NSView bunu bildirmiyor, seçici elle veriliyor.
    @objc(writeSelectionToPasteboard:types:)
    func writeSelection(to pasteboard: NSPasteboard,
                        types: [NSPasteboard.PasteboardType]) -> Bool {
        writesTo.append(pasteboard)
        guard let selectedText else { return false }
        return pasteboard.setString(selectedText, forType: .string)
    }
}

/// Seçim vermeyen sıradan görünüm.
@MainActor
final class PlainView: NSView {}
