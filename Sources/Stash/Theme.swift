import SwiftUI

enum Theme {
    static let panelTop = Color(red: 0x3A/255, green: 0x2D/255, blue: 0x50/255)
    static let panelBottom = Color(red: 0x21/255, green: 0x1D/255, blue: 0x2D/255)
    static let accent = Color(red: 0xA0/255, green: 0x6C/255, blue: 0xF5/255)
    static let cardFill = Color.white.opacity(0.08)
    static let cardStroke = Color.white.opacity(0.11)
    static let cardFillSelected = Color.white.opacity(0.17)
    static let cardStrokeSelected = Color.white.opacity(0.45)
    static let label = Color(red: 0xA9/255, green: 0x9F/255, blue: 0xC0/255)
    static let body = Color(red: 0xCD/255, green: 0xC6/255, blue: 0xDC/255)

    /// Panellerin ortak arka planı (camın olmadığı sistemlerde): şerit ve
    /// büyük önizleme aynı degradeyi paylaşıyor ki ikisi bir uygulamanın
    /// parçası gibi görünsün.
    static let panelGradient = LinearGradient(colors: [Theme.panelTop, Theme.panelBottom],
                                              startPoint: .topLeading, endPoint: .bottomTrailing)
    /// Cam panellerin tonu. Tintsiz cam arkası açıkken açılıyor ve üzerindeki
    /// açık metin okunmuyordu; koyu mor ton paneli Stash'in renginde tutuyor.
    static let glassTint = Color(red: 0x30/255, green: 0x26/255, blue: 0x44/255)
    /// Cam panelin altındaki karartma. Cam kendi başına beyaz bir arka planda
    /// gövde metnini 5,5:1, 10pt'lik etiketleri 3,7:1'e düşürüyordu; %30
    /// karartmayla 6,5:1 ve 4,3:1 (ekran görüntüsünden ölçüldü). Arkadaki
    /// içerik camdan yine seçiliyor, koyulaştırılmış hâliyle.
    static let glassScrim = 0.3

    static let cardWidth: CGFloat = 162
    static let cardHeight: CGFloat = 200
    static let cardHeightSelected: CGFloat = 224

    // Şeridin iç ölçüleri. StripView bunları birebir kullanıyor; burada tek
    // yerde durmalarının sebebi aşağıdaki stripHeight.
    static let headerHeight: CGFloat = 26
    static let headerTopPadding: CGFloat = 17
    static let contentSpacing: CGFloat = 14
    static let stripBottomPadding: CGFloat = 22

    /// Şerit yüksekliği TÜRETİLİR, sabit değil.
    ///
    /// Daha önce 300 yazıyordu ve tasarımla uyumluydu — ta ki başlığa arama
    /// alanı eklenene kadar. Başlık 26px büyüdü, toplam 303'e çıktı ve seçili
    /// kart panelin dışına taşıp kırpıldı; kimse fark etmedi çünkü sayı
    /// bağımsızdı. Türetince başlık ya da kart ölçüsü değişse de şerit
    /// kendini ayarlar.
    static var stripHeight: CGFloat {
        headerTopPadding + headerHeight + contentSpacing
            + cardHeightSelected + stripBottomPadding
    }
}

// MARK: - Panel ve kart yüzeyleri

/// Şeridin ve büyük önizlemenin kendi yüzeyi.
///
/// macOS 26+'da tonlu Liquid Glass: arka plan içerik seçiliyor, kenarlarda
/// ışık kırılıyor. Daha eskisinde opak degrade.
struct PanelSurface<S: InsettableShape>: ViewModifier {
    var shape: S

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            // Karartma camın ALTINDA (bkz. Theme.glassScrim): cam yine arkadaki
            // içeriği görüyor. Camın ÜSTÜNE bir dolgu olsaydı camı örter,
            // kenar ışığını da söndürürdü.
            content
                .background(Color.black.opacity(Theme.glassScrim), in: shape)
                .glassEffect(.regular.tint(Theme.glassTint), in: shape)
        } else {
            content.background(Theme.panelGradient)
        }
    }
}

/// Kartların yüzeyi. Normal kart camsız tonlanmıyor: üstünde okunan metin
/// panelin koyu camına yaslanıyor. Seçili kart vurgu rengiyle tonlu.
struct CardSurface: ViewModifier {
    var isSelected: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        if #available(macOS 26.0, *) {
            content.glassEffect(isSelected ? .regular.tint(Theme.accent.opacity(0.6)) : .regular, in: shape)
        } else {
            content
                .background(isSelected ? Theme.cardFillSelected : Theme.cardFill, in: shape)
                .overlay(shape.strokeBorder(isSelected ? Theme.cardStrokeSelected : Theme.cardStroke,
                                            lineWidth: 1))
        }
    }
}

extension View {
    func panelSurface<S: InsettableShape>(_ shape: S) -> some View {
        modifier(PanelSurface(shape: shape))
    }

    func cardSurface(isSelected: Bool) -> some View {
        modifier(CardSurface(isSelected: isSelected))
    }

    /// Yakındaki cam şekiller (kartlar) tek kapta: birlikte işleniyor, kenar
    /// ışıkları ve performans tek kapta kalıyor.
    @ViewBuilder
    func inGlassContainer() -> some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer { self }
        } else {
            self
        }
    }
}

// MARK: - Kontrol yüzeyleri

/// Şeridin opak arka planı ÜSTÜNDE duran küçük şekiller: sekme kapsülleri,
/// arama kutusu, kart üstü düğme grubu.
///
/// macOS 26+'da Liquid Glass (`glassEffect`); daha eskisinde bugünkü yarı
/// saydam dolgu (ve varsa ince çizgi). Ayrım `#available` ile: macOS 14–15'te
/// her yüzey bugünkü görünümünde kalıyor.
///
/// Panelin ve kartların kendi yüzeyleri için bkz. `PanelSurface` ve
/// `CardSurface`; buradaki şekiller onların ÜSTÜNDE duruyor.
struct ControlSurface<S: InsettableShape>: ViewModifier {
    var shape: S
    /// Eski sistemdeki dolgu.
    var fill: Color
    /// Eski sistemdeki çizgi; yoksa çizilmez.
    var stroke: Color?
    /// Doluysa cam hiç denenmez: seçili sekme gibi vurgu yüzeyleri her
    /// sistemde aynı düz renkte.
    var filled: Color?
    /// Basılabilir bir yüzey mi? Dokunulduğunda hafifçe tepki verir; yalnızca
    /// bilgi taşıyan yüzeylerde (sekmeler, arama kutusu) kapalı.
    var interactive: Bool = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if let filled {
            content.background(filled, in: shape)
        } else {
            translucent(content)
        }
    }

    @available(macOS 26.0, *)
    private func frosted(_ content: Content) -> some View {
        content.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
    }

    private func legacy(_ content: Content) -> some View {
        let border: Color = stroke ?? .clear
        return content.background(fill, in: shape).overlay(shape.strokeBorder(border, lineWidth: 1))
    }

    /// Cam ya da eski sistemdeki yarı saydam dolgu. Dallar ayrı fonksiyonlarda:
    /// tek gövdede iç içe `if`'ler derleyicinin tip çıkarımını zorluyordu.
    /// Şekil `AnyShape` DEĞİL, genel `InsettableShape`: bu SDK'da `AnyShape`'in
    /// `strokeBorder` üyesi yok, eski çizgi o yüzden çizilemiyordu.
    @ViewBuilder
    private func translucent(_ content: Content) -> some View {
        if #available(macOS 26.0, *) {
            frosted(content)
        } else {
            legacy(content)
        }
    }
}

extension View {
    func controlSurface<S: InsettableShape>(_ shape: S, fill: Color, stroke: Color? = nil,
                                            filled: Color? = nil, interactive: Bool = false) -> some View {
        modifier(ControlSurface(shape: shape, fill: fill, stroke: stroke,
                                filled: filled, interactive: interactive))
    }

    /// Cam, bulunduğu renk şemasına göre açık ya da koyu çizilir. Şerit her
    /// yerde koyu (Theme sabit renkler) olduğu için açık şemada cam kapsüller
    /// açık gri olur, içlerindeki açık metin okunmazdı. macOS 26+'da şema bu
    /// yüzden koyuya sabitleniyor; camın olmadığı daha eski sistemlere dokunulmuyor.
    @ViewBuilder
    func withDarkGlassScheme() -> some View {
        if #available(macOS 26.0, *) {
            environment(\.colorScheme, .dark)
        } else {
            self
        }
    }
}
