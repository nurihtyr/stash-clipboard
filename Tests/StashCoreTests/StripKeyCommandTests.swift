import Testing
import AppKit
@testable import StashCore

@Test func arrowKeysMoveTheSelection() {
    #expect(stripCommand(keyCode: 123, characters: nil, modifiers: [], isSearching: false) == .moveLeft)
    #expect(stripCommand(keyCode: 124, characters: nil, modifiers: [], isSearching: false) == .moveRight)
}

@Test func returnPastesAndOptionReturnPastesFiltered() {
    #expect(stripCommand(keyCode: 36, characters: "\r", modifiers: [], isSearching: false) == .paste(filtered: false))
    #expect(stripCommand(keyCode: 36, characters: "\r", modifiers: [.option], isSearching: false) == .paste(filtered: true))
}

@Test func commandDigitsPasteByPosition() {
    #expect(stripCommand(keyCode: 18, characters: "1", modifiers: [.command], isSearching: false) == .pasteIndex(0))
    #expect(stripCommand(keyCode: 26, characters: "9", modifiers: [.command], isSearching: false) == .pasteIndex(8))
}

@Test func controlPPins() {
    #expect(stripCommand(keyCode: 35, characters: "p", modifiers: [.control], isSearching: false) == .togglePin)
}

@Test func controlSMovesToAShelf() {
    #expect(stripCommand(keyCode: 1, characters: "s", modifiers: [.control], isSearching: false) == .moveToShelf)
}

@Test func plainCharactersBecomeSearchInput() {
    #expect(stripCommand(keyCode: 0, characters: "a", modifiers: [], isSearching: false) == .type("a"))
}

@Test func modifiedCharactersAreNotSearchInput() {
    // ⌘A "hepsini seç" olabilir; arama alanına 'a' yazmak yanlış olurdu.
    #expect(stripCommand(keyCode: 0, characters: "a", modifiers: [.command], isSearching: false) != .type("a"))
}

@Test func escapeDismisses() {
    #expect(stripCommand(keyCode: 53, characters: nil, modifiers: [], isSearching: false) == .dismiss)
}

// Delete tuşu önce kart siliyordu (Adım 3); arama açıkken bu davranış
// harf silmeyi imkansız kılıyordu. Adım 5'te Delete arama metnini siler,
// kart silme ⌘⌫'e taşınır.
@Test func deleteEditsTheSearchTextAndCommandDeleteRemovesTheCard() {
    #expect(stripCommand(keyCode: 51, characters: nil, modifiers: [], isSearching: false) == .backspace)
    #expect(stripCommand(keyCode: 51, characters: nil, modifiers: [.command], isSearching: false) == .delete)
}

@Test func arrowKeysNeverLeakIntoTheSearchText() {
    // AppKit ok/fonksiyon tuşlarını U+F700 aralığındaki karakterlerle bildirir.
    // Yukarı/aşağı eşlenmediği için bunlar `.type`'a düşüp arama kutusuna
    // görünmeyen çöp yazıyordu (kullanıcı kutulu soru işareti görüyordu).
    let up = Character(UnicodeScalar(0xF700)!)      // NSUpArrowFunctionKey
    let down = Character(UnicodeScalar(0xF701)!)    // NSDownArrowFunctionKey
    #expect(stripCommand(keyCode: 126, characters: String(up), modifiers: [], isSearching: false) == nil)
    #expect(stripCommand(keyCode: 125, characters: String(down), modifiers: [], isSearching: false) == nil)
}

@Test func functionAndControlKeysAreNotTypable() {
    let f1 = Character(UnicodeScalar(0xF704)!)      // NSF1FunctionKey
    let pageUp = Character(UnicodeScalar(0xF72C)!)  // NSPageUpFunctionKey
    #expect(stripCommand(keyCode: 122, characters: String(f1), modifiers: [], isSearching: false) == nil)
    #expect(stripCommand(keyCode: 116, characters: String(pageUp), modifiers: [], isSearching: false) == nil)
    #expect(stripCommand(keyCode: 48, characters: "\t", modifiers: [], isSearching: false) == .nextTab)
}

@Test func ordinaryTypingStillReachesTheSearchField() {
    #expect(stripCommand(keyCode: 0, characters: "a", modifiers: [], isSearching: false) == .type("a"))
    #expect(stripCommand(keyCode: 0, characters: "ş", modifiers: [], isSearching: false) == .type("ş"))
    #expect(stripCommand(keyCode: 0, characters: "A", modifiers: [.shift], isSearching: false) == .type("A"))
}

// Space iki işe yarıyor: arama boşken seçili kartın büyük önizlemesi, arama
// yazarken ise sıradan bir boşluk. Kural tek yönlü ve tam tersi düşünülemezdi:
// "design review" aramasını "design"da kesip önizleme açsaydı çok kelimeli
// arama yapılamazdı.
@Test func spaceOpensThePreviewWhenNotSearching() {
    #expect(stripCommand(keyCode: 49, characters: " ", modifiers: [], isSearching: false) == .preview)
}

@Test func spaceKeepsTypingWhileSearching() {
    #expect(stripCommand(keyCode: 49, characters: " ", modifiers: [], isSearching: true) == .type(" "))
    #expect(stripCommand(keyCode: 49, characters: " ", modifiers: [.shift], isSearching: true) == .type(" "))
}

@Test func modifiedSpaceIsNeitherAPreviewNorSearchInput() {
    // ⌘Space Spotlight'ın; şeritte hiçbir şey yapmamalı.
    #expect(stripCommand(keyCode: 49, characters: " ", modifiers: [.command], isSearching: false) == nil)
}

@Test func commandCCopiesTheSelectedCard() {
    // ⌘C (kVK_ANSI_C): eskiden işlenmiyor ve sistem sesi çalıyordu.
    #expect(stripCommand(keyCode: 8, characters: "c", modifiers: [.command], isSearching: false) == .copy)
    // ⌃C ya da çıplak C arama metni; kopyalama yalnızca ⌘C.
    #expect(stripCommand(keyCode: 8, characters: "c", modifiers: [.control], isSearching: false) != .copy)
    #expect(stripCommand(keyCode: 8, characters: "c", modifiers: [], isSearching: false) == .type("c"))
}

// MARK: - Büyük önizlemenin tuşları

@Test func spaceAndEscapeCloseThePreview() {
    // Şeritte arama yazarken boşluk olan Space, önizlemede her zaman kapatır:
    // açan tuş kapatan tuş.
    #expect(previewCommand(keyCode: 49, modifiers: []) == .close)
    #expect(previewCommand(keyCode: 53, modifiers: []) == .close)
}

@Test func previewReturnPastesAndOptionReturnPastesFiltered() {
    #expect(previewCommand(keyCode: 36, modifiers: []) == .paste(filtered: false))
    #expect(previewCommand(keyCode: 36, modifiers: [.option]) == .paste(filtered: true))
}

@Test func commandCReachesThePreviewAndModifiedSpaceDoesNothing() {
    #expect(previewCommand(keyCode: 8, modifiers: [.command]) == .copy)
    // ⌘Space ya da ⌥Space: ne kapatır ne bir şey yapar.
    #expect(previewCommand(keyCode: 49, modifiers: [.command]) == nil)
    // Çıplak harfler önizlemede anlam taşımaz — yazılacak bir arama yok.
    #expect(previewCommand(keyCode: 0, modifiers: []) == nil)
}

// MARK: - Önizleme açıkken tuşlar önce ona gidiyor

// Önizleme şeritle aynı pencerede: Space ile açıp bakarken Esc ya da Space
// yalnızca önizlemeyi kapatır, şerit açık kalır.
@Test func whileThePreviewIsOpenEscapeAndSpaceBelongToIt() {
    #expect(stripKeyOwner(isShowingPreview: true, isSearching: false, keyCode: 53, modifiers: []) == .preview(.close))
    #expect(stripKeyOwner(isShowingPreview: true, isSearching: false, keyCode: 49, modifiers: []) == .preview(.close))
    #expect(stripKeyOwner(isShowingPreview: true, isSearching: false, keyCode: 36, modifiers: []) == .preview(.paste(filtered: false)))
    #expect(stripKeyOwner(isShowingPreview: true, isSearching: false, keyCode: 8, modifiers: [.command]) == .preview(.copy))
}

// Önizleme açıkken ok tuşları seçimi gezdirir (önizleme yeni karta kayar),
// Tab sekme değiştirir; Esc şeridi kapatmaz.
@Test func everythingThePreviewDoesNotClaimStaysWithTheStrip() {
    #expect(stripKeyOwner(isShowingPreview: true, isSearching: false, keyCode: 124, modifiers: []) == .strip)
    #expect(stripKeyOwner(isShowingPreview: true, isSearching: false, keyCode: 48, modifiers: []) == .strip)
    #expect(stripKeyOwner(isShowingPreview: true, isSearching: false, keyCode: 49, modifiers: [.command]) == .strip)
    #expect(stripKeyOwner(isShowingPreview: true, isSearching: false, keyCode: 0, modifiers: []) == .strip)
}

// Önizleme kapalıyken her tuş şeridin: Esc yine şeridi kapatır.
@Test func withThePreviewClosedEveryKeyBelongsToTheStrip() {
    #expect(stripKeyOwner(isShowingPreview: false, isSearching: false, keyCode: 53, modifiers: []) == .strip)
    #expect(stripKeyOwner(isShowingPreview: false, isSearching: false, keyCode: 36, modifiers: []) == .strip)
    #expect(stripKeyOwner(isShowingPreview: false, isSearching: false, keyCode: 8, modifiers: [.command]) == .strip)
}

// Arama yazılırken önizleme açık kaldıysa (süzgeçli listede sağ tık >
// Preview) boş Space önizlemeyi değil boşluğu ilgilendirir: "design review"
// araması tamamlanabilsin. Esc yine kapatır.
@Test func spaceKeepsTypingWhileSearchingEvenWithThePreviewOpen() {
    #expect(stripKeyOwner(isShowingPreview: true, isSearching: true, keyCode: 49, modifiers: []) == .strip)
    #expect(stripKeyOwner(isShowingPreview: true, isSearching: true, keyCode: 49, modifiers: [.shift]) == .strip)
    #expect(stripKeyOwner(isShowingPreview: true, isSearching: true, keyCode: 53, modifiers: []) == .preview(.close))
}
