import AppKit

public enum StripKeyCommand: Equatable, Sendable {
    case moveLeft, moveRight
    case paste(filtered: Bool)
    case pasteIndex(Int)
    case togglePin, delete, nextTab, dismiss, moveToShelf
    case type(Character)
    case backspace
    /// Seçili kartın büyük önizlemesi (boş Space tuşu, arama yazmıyorken).
    case preview
    /// Seçili kartı panoya kopyala — kart içinde bir metin seçimiyse onu.
    case copy
}

/// Tuş eşlemesi saf bir fonksiyon: NSEvent üretmeden test edilebiliyor.
///
/// Delete tuşu (keyCode 51) arama kutusuyla kart silme arasında paylaşılıyor.
/// Arama açıkken Delete harf silmeli — aksi halde kullanıcı yazarken kartını
/// kaybeder. Kart silme bu yüzden ⌘⌫'e taşındı; Delete tek başına her zaman
/// arama metnini düzenler.
///
/// Space tuşu da aynı ikiliği yaşıyor: arama boşken seçili kartın büyük
/// önizlemesini açar (Paste'teki gibi), ama kullanıcı arama yazıyorsa boşluk
/// yazmaya devam etmeli — "design review" aramasını "design"da bırakıp
    /// önizleme açsaydı çok kelimeli arama yapılamazdı. Bu yüzden `isSearching`
/// parametre var: eşleme, arama kutusunun durumunu bilmek zorunda.
public func stripCommand(keyCode: UInt16, characters: String?,
                         modifiers: NSEvent.ModifierFlags, isSearching: Bool) -> StripKeyCommand? {
    let mods = modifiers.intersection([.command, .option, .control, .shift])
    // ⌘⌫ önce kontrol ediliyor: aşağıdaki switch'teki `case 51` kendi içinde
    // return ettiği için (fall-through yok), ona ulaşmadan önce yakalanmalı.
    if mods == [.command], keyCode == 51 { return .delete }
    // ⌘C (kVK_ANSI_C): eskiden işlenmiyor ve sistem sesi çalıyordu.
    if mods == [.command], keyCode == 8 { return .copy }
    switch keyCode {
    case 123: return .moveLeft
    case 124: return .moveRight
    case 53: return .dismiss
    case 48: return .nextTab                       // Tab
    case 51: return mods.isEmpty ? .backspace : nil // Delete
    case 36: return .paste(filtered: mods.contains(.option))
    // Space: değiştiricisiz. ⌘Space (Spotlight) gibi kombinasyonlar buraya
    // düşmez, aşağıda komut olabilir sayılıp metne dönüşmez.
    case 49 where mods.isEmpty || mods == [.shift]:
        return isSearching ? .type(" ") : .preview
    default: break
    }
    if mods == [.control], characters?.lowercased() == "p" { return .togglePin }
    if mods == [.control], characters?.lowercased() == "s" { return .moveToShelf }
    if mods == [.command], let digit = characters.flatMap({ Int($0) }), (1...9).contains(digit) {
        return .pasteIndex(digit - 1)
    }
    // Değiştiricisiz karakterler arama alanına gider; ⌘/⌃/⌥ ile basılanlar
    // komut olabilir, onları metin sanmak yanlış olur.
    if mods.isEmpty || mods == [.shift], let char = characters?.first, isTypable(char) {
        return .type(char)
    }
    return nil
}

/// Büyük önizlemenin tuşları.
public enum PreviewCommand: Equatable, Sendable {
    case close
    case paste(filtered: Bool)
    case copy
}

/// Önizlemenin tuş eşlemesi — şeridinkinden ayrı ve aynı biçimde saf.
///
/// Şeritten farkı boş Space: orada arama yazarken boşluk, burada "kapat".
/// Önizleme açıkken kullanıcı yazmıyor, bakıyor; açan tuşun kapatması da
/// beklenen hareket. Arama yazılırken açık kalmış bir önizlemede boşluğun
/// yine boşluk olması istisnası `stripKeyOwner`da.
public func previewCommand(keyCode: UInt16,
                           modifiers: NSEvent.ModifierFlags) -> PreviewCommand? {
    let mods = modifiers.intersection([.command, .option, .control, .shift])
    if mods == [.command], keyCode == 8 { return .copy }         // ⌘C (kVK_ANSI_C)
    switch keyCode {
    case 49: return mods.isEmpty ? .close : nil                  // Space
    case 53: return mods.isEmpty ? .close : nil                  // Esc
    case 36: return .paste(filtered: mods.contains(.option))     // ↵
    default: return nil
    }
}

/// Önizleme açıkken basılan tuşun sahibi.
public enum StripKeyOwner: Equatable, Sendable {
    /// Önizlemenin tuşu: kapat, yapıştır, kopyala.
    case preview(PreviewCommand)
    /// Şeridin tuşu: ok tuşları, arama, ⌘N… — ya da hiçbirine eşlenmeyen.
    case strip
}

/// Önizleme açıkken bir tuş önce kime gidiyor?
///
/// Önizleme şeritle AYNI pencerede açılıyor, yani tuşlar tek yerden geçiyor
/// (bkz. `StripPanel.sendEvent`). Kural: önizleme açıkken önce ona soruluyor.
/// Esc ve Space yalnızca önizlemeyi kapatıyor — bakmaya gelen biri tek Esc'le
/// şeridi de kapatmış olmazdı.
///
/// Tek istisna arama yazarken basılan boş Space: önizleme süzgeçli bir listede
/// sağ tıkla açılmış olabilir, orada da boşluk boşluktur (bkz. `stripCommand`).
///
/// ↵ ve ⌘C iki tarafta da aynı anlama geliyor; kural yine de tuş başına özel
/// durum yazmadan eşlemenin tamamına dayanıyor.
public func stripKeyOwner(isShowingPreview: Bool, isSearching: Bool,
                          keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> StripKeyOwner {
    guard isShowingPreview else { return .strip }
    let keepsTyping = isSearching
        && stripCommand(keyCode: keyCode, characters: " ", modifiers: modifiers, isSearching: true) == .type(" ")
    if keepsTyping { return .strip }
    return previewCommand(keyCode: keyCode, modifiers: modifiers).map(StripKeyOwner.preview) ?? .strip
}

/// Bir tuşun arama metnine girmeye hakkı var mı.
///
/// Eşlenmemiş her tuşun `.type`'a düşmesi tek başına yeterli değildi: AppKit,
/// ok ve fonksiyon tuşlarını Unicode özel kullanım alanındaki (U+F700…U+F8FF)
/// karakterlerle bildirir. Yukarı/aşağı ok tuşları bu yüzden arama kutusuna
/// görünmeyen çöp yazıyordu — kullanıcının gördüğü şey kutu içinde soru
/// işaretiydi. Buradaki kural eşlemeyi tamamlamaktan daha dayanıklı: yeni bir
/// tuş eşlenmeyi unutsa bile metne dönüşemez.
func isTypable(_ char: Character) -> Bool {
    for scalar in char.unicodeScalars {
        if (0xF700...0xF8FF).contains(scalar.value) { return false }  // fonksiyon tuşları
        if scalar.properties.generalCategory == .control { return false }
    }
    return !char.isNewline
}
