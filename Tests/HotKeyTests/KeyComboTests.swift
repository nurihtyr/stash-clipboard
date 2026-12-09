import AppKit
import Carbon.HIToolbox
import Foundation
import Testing
@testable import HotKey

@Test func defaultComboIsOptionCommandV() {
    #expect(KeyCombo.defaultCombo.displayString == "⌥⌘V")
}

@Test func displayStringOrdersModifiersTheWayMacOSDoes() {
    // macOS her yerde ⌃⌥⇧⌘ sırasını kullanır; kendi sıramızı uydurursak
    // ayarlar penceresi sistemin geri kalanından farklı görünür.
    let combo = KeyCombo(keyCode: KeyCombo.keyCodeV,
                         modifiers: KeyCombo.control | KeyCombo.option
                                  | KeyCombo.shift | KeyCombo.command)
    #expect(combo.displayString == "⌃⌥⇧⌘V")
}

@Test func combosRoundTripThroughCodableSoSettingsCanStoreThem() throws {
    let data = try JSONEncoder().encode(KeyCombo.defaultCombo)
    #expect(try JSONDecoder().decode(KeyCombo.self, from: data) == KeyCombo.defaultCombo)
}

@Test @MainActor func registeringTheSameComboTwiceReportsItIsTaken() throws {
    // Kısayol kapılıysa sessizce ölü bir kısayol bırakmak yerine hata veriyoruz;
    // ayarlar bunu kırmızı uyarıya çevirecek.
    let first = HotKeyCenter()
    try first.register(.defaultCombo) {}
    defer { first.unregister() }
    let second = HotKeyCenter()
    #expect(throws: HotKeyError.alreadyTaken) {
        try second.register(.defaultCombo) {}
    }
}

@Test func eventModifierFlagsMatchAllFourCarbonModifiers() {
    // Menü öğesi (AppKit) ve global kayıt (Carbon) ayrı değiştirici
    // aileleri kullanıyor; dördünün de doğru çevrildiğini tek tek doğruluyoruz,
    // sadece varsayılan kombinasyonun iki değiştiricisini değil.
    let combo = KeyCombo(keyCode: KeyCombo.keyCodeV,
                         modifiers: KeyCombo.control | KeyCombo.option
                                  | KeyCombo.shift | KeyCombo.command)
    #expect(combo.eventModifierFlags == [.control, .option, .shift, .command])
}

@Test func eventModifierFlagsForNonDefaultComboOmitUnsetModifiers() {
    // Varsayılan olmayan, tek değiştiricili bir kombinasyon: yalnızca ⌃⇧C —
    // ne varsayılan ⌥⌘ ne de tüm dördü. Set edilmemiş bayrakların sızmadığını
    // doğrular.
    let combo = KeyCombo(keyCode: UInt32(kVK_ANSI_C),
                         modifiers: KeyCombo.control | KeyCombo.shift)
    #expect(combo.eventModifierFlags == [.control, .shift])
}

@Test func keyEquivalentIsLowercaseForKnownKeys() {
    #expect(KeyCombo.defaultCombo.keyEquivalent == "v")
    let combo = KeyCombo(keyCode: UInt32(kVK_ANSI_C),
                         modifiers: KeyCombo.control | KeyCombo.shift)
    #expect(combo.keyEquivalent == "c")
}

@Test func keyEquivalentIsNilForUnmappedKeyCodeRatherThanGuessing() {
    // F5 (96) artık adını biliyor ama menü onu ancak ek değiştirici
    // bayraklarıyla doğru gösterir; o bayrakları eklemek yerine hiç
    // göstermiyoruz — yanlış bir kısayol göstermek hiç göstermemekten kötü.
    let f5 = KeyCombo(keyCode: 96, modifiers: KeyCombo.command)
    #expect(f5.keyEquivalent == nil)
}

// Eskiden yalnızca V, C ve Space tanınıyordu: kullanıcı kısayolu ⌥⌘K yapınca
// Ayarlar "⌥⌘#40" yazıyor, menüde ise kısayol hiç görünmüyordu.
@Test func everyLetterAndDigitHasANameAndAMenuEquivalent() {
    for keyCode: UInt32 in [0x00, 0x0C, 0x28, 0x09, 0x2E, 0x12, 0x17, 0x1D] {
        let combo = KeyCombo(keyCode: keyCode, modifiers: KeyCombo.option | KeyCombo.command)
        #expect(!combo.displayString.contains("#"), "code \(keyCode) is unnamed")
        #expect(combo.keyEquivalent?.count == 1, "code \(keyCode) has no menu equivalent")
    }
    #expect(KeyCombo(keyCode: 0x0C, modifiers: KeyCombo.option | KeyCombo.command).displayString == "⌥⌘Q")
    #expect(KeyCombo(keyCode: 0x28, modifiers: KeyCombo.option | KeyCombo.command).keyEquivalent == "k")
}

@Test func specialKeysUseTheMacOSShortcutSymbols() {
    func named(_ keyCode: UInt32, _ name: String) {
        #expect(KeyCombo(keyCode: keyCode, modifiers: KeyCombo.option | KeyCombo.command).displayString == "⌥⌘" + name)
    }
    named(0x24, "↵")   // Return
    named(0x30, "⇥")   // Tab
    named(0x31, "Space")
    named(0x33, "⌫")   // Delete
    named(0x35, "esc")
    named(0x7E, "↑")   // Up arrow
    named(0x60, "F5")
    named(0x5A, "F20")
}

@Test func menuEquivalentsCoverControlKeysButNotArrowsOrFunctionKeys() {
    let mods = KeyCombo.option | KeyCombo.command
    #expect(KeyCombo(keyCode: 0x24, modifiers: mods).keyEquivalent == "\r")      // Return
    #expect(KeyCombo(keyCode: 0x30, modifiers: mods).keyEquivalent == "\t")      // Tab
    #expect(KeyCombo(keyCode: 0x33, modifiers: mods).keyEquivalent == "\u{08}")  // Delete
    #expect(KeyCombo(keyCode: 0x7E, modifiers: mods).keyEquivalent == nil)       // Up arrow
    #expect(KeyCombo(keyCode: 0x7A, modifiers: mods).keyEquivalent == nil)       // F1
}

@Test func trulyUnknownKeyCodesFallBackToTheirNumber() {
    // 0x0A ABD klavyelerde hiçbir tuşa denk gelmiyor; değiştirici tuşlar da
    // (⇧ = 0x38) bilerek adsız. Sayı yedeği yanlış bir tuş adı vermekten
    // dürüst, menüde ise yine hiç gösterilmiyor.
    for keyCode: UInt32 in [0x0A, 0x38, 0x3F] {
        let combo = KeyCombo(keyCode: keyCode, modifiers: KeyCombo.command)
        #expect(combo.displayString == "⌘#\(keyCode)")
        #expect(combo.keyEquivalent == nil)
    }
}

@Test func handlerInstallFailureIsDistinguishableFromAlreadyTaken() {
    // register()'ın iki başarısızlık yolu (InstallEventHandler ve
    // RegisterEventHotKey) artık ayrı case'ler; çağıran taraf "kısayol kapılı"
    // ile "kısayol hiç kurulamadı" durumlarını ayırt edebilmeli.
    //
    // Gerçek bir InstallEventHandler başarısızlığını bu test ortamından
    // tetiklemenin Carbon'u sahtelemeden güvenilir bir yolu yok — register()'ın
    // bu yolda gerçekten handlerInstallFailed fırlattığını doğrulayan bir test
    // yazamadık. Burada doğrulanan, temsilin (enum case'lerinin) birbirinden
    // ayırt edilebilir olduğu; register()'ın gerçek dünyada bu case'e düştüğü
    // değil.
    #expect(HotKeyError.handlerInstallFailed(-50) != HotKeyError.alreadyTaken)
}
