import AppKit

extension NSWindow {
    /// Seçilebilir metindeki SEÇİMİ panoya kopyalar. Kopyalanabilir bir seçim
    /// yoksa hiçbir şey yazmaz ve false döner; çağıran o zaman seçili kartın
    /// tamamını kopyalıyor.
    ///
    /// Yol, Services menüsünün sözleşmesi: seçim verebilen görünüm
    /// `validRequestor(forSendType: .string, …)` sorusuna kendisiyle cevap
    /// verir ve `writeSelection(to:types:)` ile seçimi İSTENEN panoya yazar.
    ///
    /// ⌘C'nin AppKit'teki normal yolu (`performKeyEquivalent`) kullanılmıyor:
    /// SwiftUI'nin metin görünümünde tuşu "işlendi" sayıyor ama seçimi panoya
    /// yazmıyor. Yanıt zincirine gönderilen `copy:` yazıyor, ama her zaman
    /// genel panoya — yani panoyu parametre olarak alamaz, sonucu da yalnız
    /// genel panonun değişim sayısından okunabilirdi.
    func copyTextSelection(to pasteboard: NSPasteboard = .general) -> Bool {
        for sender in selectionSenders(in: contentView, preferring: firstResponder) {
            if sender.writesSelection(to: pasteboard) { return true }
        }
        return false
    }
}

/// Görünüm ağacında "üzerimdeki seçimi metin olarak verebilirim" diyenler,
/// odağın sahibi önce.
///
/// Sınama davranışa dayanıyor, sınıf adına değil — seçilebilir metnin
/// arkasındaki görünüm SwiftUI'nin özel bir sınıfı ve sürümden sürüme
/// değişiyor.
///
/// Önce odağın sahibi: iki kartta birden seçim kalmışsa en son dokunulan
/// kopyalanır, soldaki değil.
@MainActor
private func selectionSenders(in view: NSView?, preferring first: NSResponder?) -> [NSView] {
    var found: [NSView] = []
    func visit(_ view: NSView) {
        if (view.validRequestor(forSendType: .string, returnType: nil) as AnyObject?) === view {
            found.append(view)
        }
        for subview in view.subviews { visit(subview) }
    }
    if let view { visit(view) }
    return found.filter { $0 === first } + found.filter { $0 !== first }
}

private extension NSView {
    /// Services sözleşmesinin ikinci yarısı. Doğrudan çağrılamıyor: yöntem
    /// `NSTextView`da bildirilmiş ama sözleşme biçimsel — uygulayan görünüm
    /// onu tür sistemine bildirmiyor. Seçiciyi sorup imzalı işlev çevirerek
    /// çağırıyoruz; dönütü `Bool` olduğu için `perform(...)`den okunamazdı.
    func writesSelection(to pasteboard: NSPasteboard) -> Bool {
        let selector = #selector(NSTextView.writeSelection(to:types:))
        guard responds(to: selector) else { return false }
        typealias Writing = @convention(c) (AnyObject, Selector, NSPasteboard, NSArray) -> Bool
        let write = unsafeBitCast(method(for: selector), to: Writing.self)
        return write(self, selector, pasteboard, [NSPasteboard.PasteboardType.string] as NSArray)
    }
}
