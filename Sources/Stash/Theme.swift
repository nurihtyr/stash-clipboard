import SwiftUI

enum Theme {
    static let panelTop = Color(red: 0x3A/255, green: 0x2D/255, blue: 0x50/255)
    static let panelBottom = Color(red: 0x21/255, green: 0x1D/255, blue: 0x2D/255)
    static let accent = Color(red: 0xA0/255, green: 0x6C/255, blue: 0xF5/255)
    static let cardFill = Color.white.opacity(0.08)
    static let cardStroke = Color.white.opacity(0.11)
    static let cardFillSelected = Color.white.opacity(0.17)
    static let cardStrokeSelected = Color.white.opacity(0.45)

    /// Gövde metni. Camda eskisinden aydınlık: cam saydam olduğu için metnin
    /// kendisi yeterince açık olmalı (bkz. `View.glassText`). Camın olmadığı
    /// sistemlerde 0.2.0'daki renk.
    static let body: Color = {
        if #available(macOS 26.0, *) {
            return Color(red: 0xE9/255, green: 0xE5/255, blue: 0xF1/255)
        }
        return Color(red: 0xCD/255, green: 0xC6/255, blue: 0xDC/255)
    }()
    /// Tür etiketi, kaynak adı, ipuçları. Gövde metninden bir tık koyu.
    static let label: Color = {
        if #available(macOS 26.0, *) {
            return Color(red: 0xBE/255, green: 0xB4/255, blue: 0xD6/255)
        }
        return Color(red: 0xA9/255, green: 0x9F/255, blue: 0xC0/255)
    }()

    /// Panellerin ortak arka planı (camın olmadığı sistemlerde): şerit ve
    /// büyük önizleme aynı degradeyi paylaşıyor ki ikisi bir uygulamanın
    /// parçası gibi görünsün.
    static let panelGradient = LinearGradient(colors: [Theme.panelTop, Theme.panelBottom],
                                              startPoint: .topLeading, endPoint: .bottomTrailing)

    /// Camın altındaki hafif karartma.
    ///
    /// Cam kendi başına arkasını olduğu gibi geçiriyor: düz beyaz bir zeminde
    /// orta griye dönüyor ve üstündeki açık metin 2,2:1'e düşüyor (ekran
    /// görüntüsünden ölçüldü). %25 karartma bunu gövde metninde 3,9:1'e,
    /// etiketlerde 2,5:1'e taşıyor; gerisini metnin halesi kapatıyor (bkz.
    /// `View.glassText`). Oran bilerek düşük: camı koyu bir tona boyayıp
    /// %30 karartmak 0.3.0'da şeridi opak, "koyu tema" gibi gösteriyordu;
    /// arkadaki duvar kağıdının rengi içinden geçmiyordu.
    static let glassScrim = 0.25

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
/// macOS 26+'da sistemin Liquid Glass'ı, TONLAMADAN: arka plan camdan geçiyor,
/// duvar kağıdının ya da arkadaki pencerenin rengi şeride vuruyor. Cam koyu
/// şemada çiziliyor (`withDarkGlassScheme`); üstündeki metin o yüzden açık.
struct PanelSurface<S: InsettableShape>: ViewModifier {
    var shape: S

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            // Karartma camın ALTINDA: cam yine arkadaki içeriği görüyor.
            content
                .background(Color.black.opacity(Theme.glassScrim), in: shape)
                .glassEffect(.regular, in: shape)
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

    /// Camın üstündeki metnin halesi.
    ///
    /// Cam tonlanmıyor; arkası ne kadar açıksa açık metin o kadar az ayrışıyor.
    /// Düz beyaz bir zeminde tonlanmamış cam orta griye dönüyor ve 12pt'lik
    /// gövde metni 2,2:1'e düşüyordu (ekran görüntüsünden ölçüldü). Camı
    /// koyulaştırarak bunu kapatmak camı opaklaştırıyordu: şerit koyu mor bir
    /// "koyu tema" gibi görünüyordu. Hale ise metnin hemen bitişiğinde iş
    /// görüyor, cam saydam kalıyor — Dock'taki uygulama adlarındaki aynı
    /// hareket: düz beyaz zeminde yakın çekimle doğrulandı, gövde metni net
    /// okunuyor. Camın olmadığı sistemlerde dokunulmuyor.
    @ViewBuilder
    func glassText() -> some View {
        if #available(macOS 26.0, *) {
            shadow(color: .black.opacity(0.8), radius: 1.5, y: 0.5)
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
