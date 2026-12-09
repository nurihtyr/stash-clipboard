import Carbon.HIToolbox
import Foundation

/// Sanal tuş kodunun kullanıcıya gösterilecek adı.
///
/// Tablo Carbon'un sabitlerine (kVK_…) göre, ABD (ANSI) klavye düzeninden
/// kuruldu; her girdinin yanında o sabit yazıyor. Carbon kodları tuşun
/// yazdığı harfe değil KONUMUNA bağlı: QWERTY türevi klavyelerde (Türkçe Q
/// dahil) harfler ve rakamlar aynı konumda, yalnızca ABD'de simge olan
/// tuşlara denk gelen harfler (Ğ, Ü, Ş, İ, Ö, Ç) ABD'deki simgeleriyle
/// görünür.
///
/// Aktif klavye düzenini sormak (`UCKeyTranslate`) daha doğru olurdu, ama o
/// işlevin parametre sırası SDK sürümleri arasında değişmiş: bu SDK'ya göre
/// yazılan çağrı daha eski Xcode'da derlenmiyor. Sabit tablo her yerde aynı
/// derleniyor; düzene bağlı yanlış simge kozmetik bir kusur.
enum KeyNames {
    /// Harfler. Sıra fiziksel değil ADB numarası: A S D F H G Z X C V B Q W
    /// E R Y T, sonra alt sıradan O U I P L J K N M.
    private static let letters: [UInt32: Character] = [
        0x00: "A", 0x01: "S", 0x02: "D", 0x03: "F", 0x04: "H", 0x05: "G",
        0x06: "Z", 0x07: "X", 0x08: "C", 0x09: "V", 0x0B: "B", 0x0C: "Q",
        0x0D: "W", 0x0E: "E", 0x0F: "R", 0x10: "Y", 0x11: "T", 0x1F: "O",
        0x20: "U", 0x22: "I", 0x23: "P", 0x25: "L", 0x26: "J", 0x28: "K",
        0x2D: "N", 0x2E: "M",
    ]

    /// Rakamlar, üst sıranın fiziksel düzeninde: 1 2 3 4 6 5 = 9 7 - 8 0.
    private static let digits: [UInt32: Character] = [
        0x12: "1", 0x13: "2", 0x14: "3", 0x15: "4", 0x16: "6", 0x17: "5",
        0x19: "9", 0x1A: "7", 0x1C: "8", 0x1D: "0",
    ]

    /// Harf ve rakam olmayan tuşlar; adlar macOS'ın kendi kısayol gösterimi.
    /// Değiştirici tuşlar (Shift, ⌘, ⌥, ⌃) bilerek yok: tek başlarına kısayol
    /// olamazlar.
    private static let namedKeys: [UInt32: String] = [
        0x24: "↵",     // kVK_Return
        0x30: "⇥",     // kVK_Tab
        0x31: "Space", // kVK_Space
        0x33: "⌫",     // kVK_Delete
        0x35: "esc",   // kVK_Escape
        0x72: "?",     // kVK_Help
        0x73: "↖",     // kVK_Home
        0x74: "⇞",     // kVK_PageUp
        0x75: "⌦",     // kVK_ForwardDelete
        0x77: "↘",     // kVK_End
        0x79: "⇟",     // kVK_PageDown
        0x7B: "←",     // kVK_LeftArrow
        0x7C: "→",     // kVK_RightArrow
        0x7D: "↓",     // kVK_DownArrow
        0x7E: "↑",     // kVK_UpArrow
        0x7A: "F1", 0x78: "F2", 0x63: "F3", 0x76: "F4", 0x60: "F5",
        0x61: "F6", 0x62: "F7", 0x64: "F8", 0x65: "F9", 0x6D: "F10",
        0x67: "F11", 0x6F: "F12", 0x69: "F13", 0x6B: "F14", 0x71: "F15",
        0x6A: "F16", 0x40: "F17", 0x4F: "F18", 0x50: "F19", 0x5A: "F20",
    ]

    /// `NSMenuItem.keyEquivalent`'in anladığı denetim karakterleri. Ok ve F
    /// tuşları burada DEĞİL: menü onları ancak ek değiştirici bayraklarıyla
    /// doğru gösterir, o bayrakları eklemek yerine hiç göstermiyoruz.
    private static let menuControlCharacters: [UInt32: String] = [
        0x24: "\r",       // Return
        0x30: "\t",       // Tab
        0x31: " ",        // Space
        0x33: "\u{08}",   // Delete
        0x35: "\u{1b}",   // Escape
    ]

    /// Tuşun gösterilen adı. Tanınmayan kod için `"#42"`: numara yedeği,
    /// yanlış bir tuş adı değil.
    static func name(for keyCode: UInt32) -> String {
        if let named = namedKeys[keyCode] { return named }
        if let character = printable(keyCode) { return String(character) }
        return "#\(keyCode)"
    }

    /// Menü öğesi için küçük harfli, tek karakterlik karşılık — yalnızca
    /// menünün doğru gösterebildiği tuşlar için dolu.
    static func menuCharacter(for keyCode: UInt32) -> Character? {
        if let character = printable(keyCode) {
            return character.isLetter ? Character(character.lowercased()) : character
        }
        return menuControlCharacters[keyCode].flatMap { $0.first }
    }

    private static func printable(_ keyCode: UInt32) -> Character? {
        letters[keyCode] ?? digits[keyCode]
    }
}
