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

    /// Panellerin ortak arka planı: şerit ve büyük önizleme aynı degradeyi
    /// paylaşıyor ki ikisi bir uygulamanın parçası gibi görünsün.
    static let panelGradient = LinearGradient(colors: [Theme.panelTop, Theme.panelBottom],
                                              startPoint: .topLeading, endPoint: .bottomTrailing)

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

// MARK: - Kontrol yüzeyleri

/// Şeridin opak arka planı ÜSTÜNDE duran küçük şekiller: sekme kapsülleri,
/// arama kutusu, kart üstü düğme grubu.
///
/// macOS 26+'da Liquid Glass (`glassEffect`); daha eskisinde bugünkü yarı
/// saydam dolgu (ve varsa ince çizgi). Ayrım `#available` ile: macOS 14–15'te
/// her yüzey bugünkü görünümünde kalıyor.
///
/// Cam bilerek yalnızca bu küçük yüzeylerde: kartlarda ve panel arka planında
/// değil. Üzerinde onlarca küçük metin okunan büyük bir cam yüzey, arkasındaki
/// içeriği göstererek onları okunmaz kılar; denetimler ise camla hem ayrışır
/// hem sistemin geri kalanına benzer.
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
