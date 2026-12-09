import PasteboardKit
import Store
import StashCore
import SwiftUI

struct ClipCardView: View {
    @ObservedObject var model: StripModel
    let clip: Clip
    let isSelected: Bool

    // Bilerek klibin kimliğine (Store.Clip.id, ForEach'te .id(clip.id) ile
    // eşleşir) bağlı, panel-genelinde değil: LazyHStack kaydırırken kartları
    // geri kullanabilir ama SwiftUI @State'i identity'e göre taşır, pozisyona
    // göre değil — yanlış kartın açığa çıkması bu yüzden olmuyor. Panel her
    // kapanışta gerçek pencere/host view'ı da atılıp yeniden kuruluyor
    // (bkz. AppDelegate.toggleStrip), o yüzden yeniden açılış zaten maskeli
    // başlıyor; burada ekstra bir "sıfırla" mantığı gerekmiyor.
    @State private var revealed = false

    // Sabitleme/⋯ kontrolleri sadece fare kartın üstündeyken görünür (bkz.
    // dosya sonundaki hoverControls). Aynı sebeple identity'e bağlı: panel
    // her açılışta yeniden kurulduğundan burada da fazladan bir "sıfırla"
    // gerekmiyor.
    @State private var isHovering = false

    /// Kontroller hover'a DEĞİL, "bu kartla ilgileniliyor mu"ya bağlı.
    ///
    /// Sadece hover'a bağlıyken klavyeyle gezen biri sabitle ve ⋯ düğmelerini
    /// hiç göremiyordu — oysa bu düğmelerin var olma sebebi tam olarak
    /// keşfedilebilirlikti. Ok tuşlarıyla seçilen kart da imlecin üstündeki
    /// kart kadar "ilgilenilen" karttır.
    private var controlsVisible: Bool { isHovering || isSelected }
    @State private var showingNewShelfPrompt = false
    @State private var newShelfName = ""
    @State private var shelfCreationError: String?

    // Tür etiketi ve "hassas mı" kararı Clip üzerinde tek yerde (bkz.
    // ClipMasking.swift): büyük önizleme de aynı ikisini kullanıyor.
    private var displayText: String {
        guard let text = clip.text else { return "" }
        guard clip.isSensitive, !revealed else { return text }
        return SensitivePatterns.mask(text)
    }

    /// Kart üzerindeki metin seçilebilir mi? Yalnızca GERÇEK metin görünürken.
    /// Maskeli kartta seçilecek şey nokta dizisi olurdu; orada çift tık hâlâ
    /// "açığa çıkar" hareketi olarak kalmalı, sözcük seçmeyle çakışmamalı.
    private var allowsTextSelection: Bool { !(clip.isSensitive && !revealed) }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(clip.typeLabel)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .kerning(0.6)
                    .foregroundStyle(Theme.label)
                Spacer()
                if clip.isSensitive, !revealed {
                    Text("double-click to reveal")
                        .font(.system(size: 9)).foregroundStyle(Theme.label.opacity(0.7))
                }
                // Kontroller görünürken bu ikonun yerini oradaki sabitle
                // düğmesi alır — o düğme dolu/boş ikonuyla zaten aynı durumu
                // anlatıyor (bkz. o değişkenin üstündeki not), ikisini aynı
                // anda göstermek aynı bilgiyi iki kere basardı.
                if clip.pinned, !controlsVisible {
                    Image(systemName: "pin.fill").font(.system(size: 9))
                        .foregroundStyle(Theme.accent)
                }
            }
            content
            if let source = clip.sourceName {
                Text(source)
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.label.opacity(0.8))
                    .lineLimit(1)
            }
        }
        .padding(12)
        .frame(width: Theme.cardWidth,
               height: isSelected ? Theme.cardHeightSelected : Theme.cardHeight,
               alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 11)
                .fill(isSelected ? Theme.cardFillSelected : Theme.cardFill))
        .overlay(
            RoundedRectangle(cornerRadius: 11)
                .stroke(isSelected ? Theme.cardStrokeSelected : Theme.cardStroke, lineWidth: 1))
        .shadow(color: .black.opacity(isSelected ? 0.4 : 0), radius: 10, y: 6)
        .animation(.easeOut(duration: 0.12), value: isSelected)
        // Yalnızca MASKELİ kartta takılıyor (bkz. RevealOnDoubleClick): tek
        // tıklama zaten StripView'de seçim yapıyor, çift tık ise açığa
        // çıkarıyor. Seçilebilir metinli bir karta da takılsaydı sözcük
        // seçmeyle çakışırdı.
        .modifier(RevealOnDoubleClick(isEnabled: clip.isSensitive && !revealed) { revealed = true })
        // Kontroller kartın üstüne BİNDİRİLİYOR (overlay), VStack'e satır
        // olarak eklenmiyor: aksi halde görünmelerinin kendisi kartın
        // boyunu değiştirip metni kaydırırdı — brief'in yasakladığı tam da
        // bu. onHover, hover'da mı olduğumuzu söyleyen tek gerçek kaynak;
        // .overlay içindeki `if` de ondan başka bir şeye bakmıyor.
        .overlay(alignment: .topTrailing) {
            if controlsVisible { hoverControls.padding(8) }
        }
        .onHover { hovering in isHovering = hovering }
        // Sağ tık: hover kontrollerindekilere aynı eylemler, tek menüde.
        // Fareyle keşfedilen ikinci yol (issue #3'ün ilk isteği bu menüdeki
        // "Copy").
        .contextMenu { cardMenu }
        .alert("New Shelf", isPresented: $showingNewShelfPrompt) {
            TextField("Shelf name", text: $newShelfName)
            Button("Create") { createShelfAndMove() }
            Button("Cancel", role: .cancel) { newShelfName = "" }
        } message: {
            Text("Give the shelf a name.")
        }
        .alert("Couldn't create shelf", isPresented: Binding(
            get: { shelfCreationError != nil },
            set: { if !$0 { shelfCreationError = nil } }
        )) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(shelfCreationError ?? "")
        }
    }

    /// Sağ tık menüsü. Hover kontrolleriyle AYNI ilkeyi izliyor: tıklanan
    /// kart üzerinde çalışır, seçili kart üzerinde değil.
    @ViewBuilder private var cardMenu: some View {
        // Maskeli kartta da kopyalanabilir: içerik zaten kullanıcının kendi
        // panosundan geldi, "Copy" onu geri götürüyor. Gizleyen şey omuz
        // üstünden okunma tehlikesi — ekran — panonun kendisi değil.
        Button("Copy") { model.copyToClipboard(id: clip.id) }
        Button("Preview") { model.requestPreview(id: clip.id) }
        Divider()
        Button(clip.pinned ? "Unpin" : "Pin") { try? model.togglePin(id: clip.id) }
        Menu("Move to Shelf") { shelfMenuItems }
        Divider()
        Button("Delete", role: .destructive) { try? model.delete(id: clip.id) }
    }

    /// Sabitle düğmesi + ⋯ taşma menüsü. İkisi de HOVERED kartı hedefler,
    /// seçili kartı değil (bkz. StripModel'in "Kart-başına eylemler" bölümü)
    /// — model.select(...)'i önce çağırıp sonra `…Selected`i kullanmak
    /// kısayol gibi görünür ama ↵'in yapıştıracağı kartı sessizce değiştirir.
    private var hoverControls: some View {
        HStack(spacing: 6) {
            Button {
                try? model.togglePin(id: clip.id)
            } label: {
                Image(systemName: clip.pinned ? "pin.fill" : "pin")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(clip.pinned ? Theme.accent : Theme.body)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .help(clip.pinned ? "Unpin (⌃P)" : "Pin (⌃P)")

            // Silme burada, çıplak bir çöp kutusu ikonu olarak DEĞİL: 162pt
            // genişlikte iki ikon zaten sıkışık dururdu, ve yıkıcı eylemi bir
            // kademe gömmek bilinçli bir seçim (brief'in gerekçesi).
            Menu {
                shelfMenuItems
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.body)
                    .frame(width: 20, height: 20)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Move to shelf (⌃S) · Delete (⌘⌫)")
        }
        .padding(4)
        // Basılabilir düğmelerin yüzeyi: macOS 26+'da etkileşimli cam,
        // daha eskisinde bugünkü dolgu (bkz. ControlSurface).
        .controlSurface(Capsule(), fill: Theme.cardFillSelected,
                        stroke: Theme.cardStroke, interactive: true)
    }

    /// "Rafa taşı" listesi. Hover menüsü ve sağ tık menüsü aynı listeyi
    /// basıyor; raf ekleme/silme davranışı tek yerde kalsın diye ayrı.
    @ViewBuilder private var shelfMenuItems: some View {
        ForEach(model.shelves) { shelf in
            Button(shelf.name) {
                try? model.moveToShelf(id: clip.id, shelfID: shelf.id)
            }
        }
        if !model.shelves.isEmpty { Divider() }
        Button("New Shelf…") {
            newShelfName = ""
            showingNewShelfPrompt = true
        }
    }

    /// `try? model.createShelf` yerine hatayı yakalayıp gösteriyor: boş ad
    /// `createShelf`i StoreError ile düşürür (bkz. AppDelegate'teki ⌃S
    /// akışının aynı gerekçesi), sessizce yutmak kullanıcıyı "Oluştur"a
    /// bastığı hâlâ hiçbir şey olmamış gibi bırakırdı.
    private func createShelfAndMove() {
        let name = newShelfName
        newShelfName = ""
        do {
            let shelf = try model.createShelf(name: name)
            try model.moveToShelf(id: clip.id, shelfID: shelf.id)
        } catch {
            shelfCreationError = "\(error)"
        }
    }

    @ViewBuilder private var content: some View {
        if clip.kind == .image {
            // Küçük resim varsa onu tercih et: LazyHStack görünüme yakın
            // kartları kursa da her kart hâlâ NSImage(contentsOfFile:) ile
            // senkron çözüyor — orijinal ekran görüntüsünü değil, küçük
            // resmi çözmek bu maliyeti gerçekten düşürüyor. Küçük resim
            // üretilememişse (üretim başarısız olmuş ya da bu klip küçük
            // resimler eklenmeden önce yakalanmış) orijinale dönmek zorunlu:
            // yoksa her eski klip bu düşer.
            if let path = clip.thumbPath, let image = NSImage(contentsOfFile: path) {
                preview(image)
            } else if let path = clip.imagePath, let image = NSImage(contentsOfFile: path) {
                preview(image)
            } else {
                // Budanmış veya kayıp görsel: kart yalan söylemesin.
                Text("image no longer kept")
                    .font(.system(size: 11)).foregroundStyle(Theme.label)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        } else {
            // Metin seçilebilir (issue #3'ün ikinci isteği): kart içinden bir
            // parçayı sürükleyip ⌘C ile almak. Seçim varken ⌘C seçimi kopyalar,
            // yoksa seçili kartın tamamını (bkz. AppDelegate, `.copy`).
            //
            // Koşullu seçim `if` ile, üçlü ifadeyle DEĞİL: `textSelection` bu
            // SDK'da tek bir seçilebilirlik tipi kabul ediyor, `.enabled` ile
            // `.disabled` aynı ifadede birleşemiyor.
            if allowsTextSelection {
                // Kimlik seçim sayacına bağlı: seçili kart değişince metin
                // görünümü yeniden kuruluyor, başka kartta kalmış eski seçim
                // ⌘C'ye bir daha görünmüyor (bkz. StripModel.textEpoch).
                bodyText
                    .id(model.textEpoch)
                    .textSelection(.enabled)
                    // Seçilebilir metin tıklamayı yutuyor: kart seviyesindeki
                    // onTapGesture (StripView) metne tıklayınca çalışmıyor,
                    // tıklanan kart seçilmiyordu. Eşzamanlı hareket metne
                    // TIKLAMAYI görüyor; sürüklemeyi görmüyor — sürükleme
                    // yalnızca metin seçiyor, seçili kartı değiştirmiyor.
                    .simultaneousGesture(TapGesture().onEnded { model.select(id: clip.id) })
            } else {
                bodyText
            }
        }
    }

    private var bodyText: some View {
        Text(displayText)
            .font(.system(size: 12.5))
            .foregroundStyle(Theme.body)
            .lineLimit(6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// Görsel önizlemesi.
    ///
    /// `.clipped()` şart: `scaledToFill` görseli önerilen alandan BÜYÜK
    /// hesaplar, `.frame(maxWidth:)` ise yalnızca üst sınır önerir, kırpmaz —
    /// `.clipShape` de görünümün kendi (çoktan taşmış) sınırlarına uygulandığı
    /// için taşmayı kesmez. Yatay bir görsel (ekran görüntüleri hep öyledir)
    /// bu yüzden kartın dışına çıkıp yanındaki kartın üstüne biniyordu; dikey
    /// görsellerde belli olmadığı için gözden kaçmıştı.
    @ViewBuilder private func preview(_ image: NSImage) -> some View {
        // Kap `Color.clear`, görsel onun ÜSTÜNE bindiriliyor.
        //
        // Görseli doğrudan `.frame(maxWidth: .infinity).clipped()` ile
        // sınırlamak işe yaramıyor: maxWidth kesin bir boyut dayatmaz, yalnızca
        // üst sınır önerir; scaledToFill kendi taşmış boyutunu bildirince
        // çerçeve de o boyutu alır ve clipped() kesecek bir şey bulamaz.
        // Color.clear ise önerilen boyutu olduğu gibi kabul eder, dolayısıyla
        // kırpma gerçekten kartın alanına uygulanır.
        Color.clear
            .overlay(
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            )
            .clipShape(RoundedRectangle(cornerRadius: 7))
    }

}

/// Maskeli kartta çift tıkla açığa çıkarma. `isEnabled` yalnızca maskeli
/// kartta doğru; kapalıyken HİÇ hareket takılmıyor — koşullu hareket
/// `onTapGesture`'a `if` verilemediği için ayrı bir değiştirici.
private struct RevealOnDoubleClick: ViewModifier {
    let isEnabled: Bool
    let reveal: () -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if isEnabled {
            content.onTapGesture(count: 2, perform: reveal)
        } else {
            content
        }
    }
}
