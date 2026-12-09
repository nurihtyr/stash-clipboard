import AppKit
import ImageIO
import Store
import SwiftUI
import UniformTypeIdentifiers

/// Önizlemede o an gösterilen içerik ve pencerede kapladığı yer.
struct PreviewContent {
    let clip: Clip
    /// Görsel klipler için pencere boyutuna göre önceden çözülmüş görsel
    /// (bkz. `PreviewImage`); diğer türlerde, ya da dosya artık diskte
    /// değilse nil.
    let image: NSImage?
    /// Görselin görünümdeki çerçevesi (nokta). Sütunun genişliği ve yüksekliği
    /// bundan türetildiği için görünüm aynı sayıyı kullanıyor — ikisi ayrılsa
    /// görsel ya kırpılır ya da etrafında boşluk kalırdı.
    let imageSize: CGSize?
    /// Önizleme sütununun penceredeki genişliği ve yüksekliği (nokta). Şerit
    /// penceresi yükseklik kadar yükseliyor; sütun genişlikte ortalanıyor.
    let width: CGFloat
    let height: CGFloat
}

/// Önizlemenin ölçüleri. Tek yerde: pencereyi büyüten kod da görünümü çizen
/// kod da buradan okuyor.
enum PreviewLayout {
    /// Metin kartları için sütun genişliği: kısa metin de uzun metin de aynı
    /// genişlikte açılır, yükseklik içeriğe göre değişir. Şerit tüm ekran
    /// genişliğinde; 15pt'lik metin bu genişlikte satır başına ~85 karakter
    /// oluyor, okunabilir satır uzunluğu bu aralıkta.
    static let contentWidth: CGFloat = 640
    /// İçerikle sütun kenarı arasındaki boşluk (`ClipPreviewView`'da aynı).
    static let contentPadding: CGFloat = 22
    /// Önizlemenin amacı büyütmek: kartta küçük kalan bir simge burada en az
    /// bu kadar uzun kenarla görünür.
    static let minimumImageLongEdge: CGFloat = 160
    /// Önizleme, ekranın görünen alanının bu kesrini ne genişlikte ne yükseklikte
    /// aşamaz.
    static let maximumFractionOfVisibleArea: CGFloat = 0.7
    /// Önizlemeyle şerit arasındaki ayırıcının kalınlığı (`StripContainerView`).
    static let dividerHeight: CGFloat = 1

    /// Önizlemenin açılabileceği en büyük yer.
    ///
    /// Yükseklik şeridin taban çerçevesinin üstünden ekranın görünür alanının
    /// üstüne kadar: pencere tek parça olduğu için önizleme şeridin üstünden
    /// başka bir yere açılamaz. Menü çubuğunun altında kalmayı da bu sağlıyor.
    static func limits(visibleArea: NSRect, baseFrame: NSRect) -> CGSize {
        let room = max(visibleArea.maxY - baseFrame.maxY, 0)
        return CGSize(
            width: (visibleArea.width * maximumFractionOfVisibleArea).rounded(.down),
            height: min(room, visibleArea.height * maximumFractionOfVisibleArea).rounded(.down))
    }
}

/// Seçili kartın büyük önizlemesi: şeritle AYNI pencerede, şeridin üstünden
/// yükselen bölüm.
///
/// Neden ayrı pencere değil: Liquid Glass pencerenin klavye odağına bağlı.
/// İkinci pencere odağı alınca şerit "etkin değil" görünümüne dönüyor, camı
/// soluk griye çıkıyor ve üzerindeki metin 2,9:1'e düşüyordu (ekran
/// görüntüsünden ölçüldü); odağı şeride geri verince bu kez önizleme
/// soluyordu. Tek pencerede odağı kimin tuttuğu sorusu kalmıyor: cam her
/// zaman tek parça ve canlı.
///
/// `ObservableObject`: şeridin kök görünümü (`StripContainerView`) içeriği
/// doğrudan gözlemliyor. Pencereyi büyüten de burası. Komutlar (kapat,
/// yapıştır, kopyala) yine `AppDelegate`'te: ne zaman yapıştırılacağını ve ne
/// zaman ses çalınacağını orası biliyor (bkz. `stripKeyOwner`).
@MainActor
final class PreviewPresenter: ObservableObject {
    @Published private(set) var content: PreviewContent?

    /// Önizlemenin açık olduğu şerit penceresi; kapanınca onu eski
    /// yüksekliğine döndürüyor.
    private weak var strip: StripPanel?

    var isShowing: Bool { content != nil }

    /// `clip`in büyük önizlemesini açar: içeriği ölçer, sonra şerit penceresini
    /// o kadar yükseltir. Aynı kart zaten açıkken dokunmaz.
    ///
    /// Boyut içeriğe göre ve iki adımda: önce görünümün süsleri (başlık, ipucu
    /// satırı, boşluklar) ölçülür, görsel süsler çıkınca kalan yeri alır.
    /// Sayılar iki yerde yazılı olsaydı pencere ile görünüm birbirinden
    /// sapar, görsel ya kırpılır ya da etrafında boşluk kalırdı.
    func show(clip: Clip, on strip: StripPanel, screen: NSScreen) {
        if content?.clip.id == clip.id, self.strip === strip { return }
        self.strip = strip
        let limits = PreviewLayout.limits(visibleArea: screen.visibleFrame, baseFrame: strip.baseFrame)

        var image: NSImage?
        var imageSize: CGSize?
        if clip.kind == .image {
            let pixels = (clip.imagePath ?? clip.thumbPath).flatMap(PreviewImage.pixelSize(ofFile:)) ?? .zero
            imageSize = previewImageSize(
                pixelSize: pixels,
                limits: CGSize(width: limits.width - 2 * PreviewLayout.contentPadding,
                               height: limits.height - Self.imageChromeHeight(of: clip)))
            if let path = clip.imagePath ?? clip.thumbPath, let imageSize,
               imageSize.width > 0, imageSize.height > 0 {
                // Uzun kenar ekranın ölçeğiyle çarpılıyor: Retina'da aynı
                // nokta boyutu iki katı piksel demek, bulanık görünmesin.
                let longest = max(imageSize.width, imageSize.height)
                image = PreviewImage.load(path, maxPixelSize: longest * screen.backingScaleFactor,
                                          scale: screen.backingScaleFactor)
            }
        }
        // Metin sabit genişlikte bir sütunda satıra yayılıp ölçülür; görsel
        // kendi çerçevesiyle gelir, sütun ona göre açılır. Sınır her ikisinde
        // `limits`.
        let columnWidth = clip.kind == .image
            ? min((imageSize?.width ?? 0) + 2 * PreviewLayout.contentPadding, limits.width)
            : min(PreviewLayout.contentWidth, limits.width)
        let view = ClipPreviewView(clip: clip, image: image, imageSize: imageSize) { [weak self] in
            self?.close()
        }
        let size = previewWindowSize(view, wrappingAtWidth: columnWidth, limits: limits)
        content = PreviewContent(clip: clip, image: image, imageSize: imageSize,
                                 width: size.width, height: size.height)
        strip.showPreview(height: size.height + PreviewLayout.dividerHeight, on: screen)
    }

    /// Kapatır ve şeridi eski yüksekliğine döndürür.
    ///
    /// `collapsing` false iken yalnızca içerik siliniyor: şerit zaten
    /// kapanıyor, kapalı bir pencereyi boyutlamak boşuna — bir sonraki açılış
    /// çerçeveyi baştan kuruyor.
    func close(collapsing: Bool = true) {
        guard content != nil else { return }
        content = nil
        if collapsing { strip?.hidePreview() }
    }

    /// Görünümün, görselin dışında kalan yüksekliği: başlık, ipucu satırı ve
    /// boşluklar. Pikseli olmayan 1×1'lik bir görüntüyle ölçülüp görüntünün
    /// boyutu düşülüyor — çizim yok, yalnızca yerleşim. "Görsel artık
    /// saklanmıyor" satırı buraya girmiyor: o yer tutucunun yüksekliği
    /// gerçek görselin payından düşülmezdi.
    private static func imageChromeHeight(of clip: Clip) -> CGFloat {
        let unit = CGSize(width: 1, height: 1)
        let sized = previewIdealSize(
            ClipPreviewView(clip: clip, image: NSImage(size: unit), imageSize: unit, onClose: {})
                .measured(atWidth: PreviewLayout.contentWidth))
        return sized.height - 1
    }
}

/// Önizleme açıkken şerit penceresinin çerçevesi: alt kenarı yerinde, üst
/// kenarı `previewHeight` kadar yukarıda. Ekranın görünür alanından yukarı
/// taşamaz; sığmayan kısım pencereye hiç eklenmez.
///
/// Ayrı ve saf: gerçek pencere ya da ekran kurmadan test edilebilsin diye.
func expandedStripFrame(base: NSRect, previewHeight: CGFloat, visibleArea: NSRect) -> NSRect {
    let room = max(visibleArea.maxY - base.maxY, 0)
    return NSRect(x: base.minX, y: base.minY, width: base.width,
                  height: base.height + min(max(previewHeight, 0), room))
}

/// Görsel klibin görünüm boyutu: en boy oranı korunarak sınırlara sığar;
/// küçük görseller `minimumImageLongEdge`'e kadar büyütülür ama sınırları
/// aşamaz. Çözülemeyen görsel için sıfır boyut.
func previewImageSize(pixelSize: CGSize, limits: CGSize) -> CGSize {
    guard pixelSize.width > 0, pixelSize.height > 0 else { return .zero }
    let fit = min(limits.width / pixelSize.width, limits.height / pixelSize.height, 1)
    let enlarge = PreviewLayout.minimumImageLongEdge / max(pixelSize.width, pixelSize.height)
    let scale = max(fit, enlarge)
    // En yakın tam sayıya yuvarla, sonra sınıra kelepçele: sıfırdan yuvarlama
    // "tam sınır kadar" olan kenarı bir piksel küçültürdü (600/1964·1964
    // kayan noktada 599.999… çıkabiliyor).
    return CGSize(width: min((pixelSize.width * scale).rounded(), limits.width),
                  height: min((pixelSize.height * scale).rounded(), limits.height))
}

/// Görünümün ideal boyutu. `View.sizeThatFits` bu SDK'da yok; ölçüm
/// `NSHostingView` üzerinden yapılıyor.
@MainActor
func previewIdealSize<V: View>(_ view: V) -> CGSize {
    let size = NSHostingView(rootView: AnyView(view)).fittingSize
    return CGSize(width: ceil(size.width), height: ceil(size.height))
}

/// Önizleme sütununun boyutu: içeriğin SABİT bir genişlikte yarattığı yükseklik.
///
/// `fittingSize` görünümün İDEAL boyutunu verir; uzun bir metnin ideali tek
/// satırdır, yani sınırsız genişlik. Oysa pencereyi ilgilendiren soru "bu
/// metin 640pt'de kaç satıra yayılıyor?". `MeasuredAtWidth` bunu ölçer ve
/// sonucu kendi ideali olarak bildirir; ölçümü yapan tek yer yine SwiftUI'nin
/// kendisi, ayrı bir satır sayma yok.
@MainActor
func previewWindowSize<V: View>(_ view: V, wrappingAtWidth width: CGFloat,
                                limits: CGSize) -> CGSize {
    let ideal = previewIdealSize(view.measured(atWidth: width))
    return CGSize(width: min(ideal.width, limits.width),
                  height: min(ideal.height, limits.height))
}

extension View {
    /// Ideal boyutunu "bu genişlikte ölçülmüş boyutum" yapar (bkz.
    /// `previewWindowSize`).
    func measured(atWidth width: CGFloat) -> some View {
        modifier(MeasureAtWidth(width: width))
    }
}

private struct MeasureAtWidth: ViewModifier {
    let width: CGFloat

    func body(content: Content) -> some View {
        MeasuredAtWidthLayout(width: width) { content }
    }
}

private struct MeasuredAtWidthLayout: Layout {
    let width: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        // Öneriyi bilerek yok sayıyoruz: ideal boyut sorulduğunda bile sabit
        // genişlikteki ölçümü bildiriyoruz — bütün amaç bu.
        guard let child = subviews.first else { return .zero }
        return child.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, anchor: .topLeading,
                              proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}

/// Önizlemede gösterilecek görseli diske gitmeden büyütmemek için ImageIO'dan
/// çözer: tam çözünürlüklü bir ekran görüntüsünü (5K'ya kadar) olduğu gibi
/// çözmek yüzlerce milisaniye ve onlarca MB demek; pencere zaten o kadarını
/// gösteremiyor.
enum PreviewImage {
    /// Görselin piksel boyutu — yalnızca başlığı okur, pikselleri çözmez.
    /// EXIF yönelimi uygulanmış hâliyle (döndürülmüş fotoğrafta en/boy yer
    /// değiştirir), çünkü `load` da yönelimi uygulayarak çiziyor.
    static func pixelSize(ofFile path: String) -> CGSize? {
        guard let source = CGImageSourceCreateWithURL(
            URL(fileURLWithPath: path) as CFURL,
            [kCGImageSourceShouldCache: false] as CFDictionary),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)
                as? [String: Any],
            let width = properties[kCGImagePropertyPixelWidth as String] as? NSNumber,
            let height = properties[kCGImagePropertyPixelHeight as String] as? NSNumber else { return nil }
        let rotated = ((properties[kCGImagePropertyOrientation as String] as? NSNumber)?.intValue ?? 1) >= 5
        return CGSize(width: rotated ? height.doubleValue : width.doubleValue,
                      height: rotated ? width.doubleValue : height.doubleValue)
    }

    /// Uzun kenarı `maxPixelSize`'ı aşmayacak şekilde çözülmüş görsel; nokta
    /// boyutu piksel boyutuna orantılı, yani görüntü bulanıklaştırılmadan
    /// ya da oranı bozulmadan pencereye oturur.
    static func load(_ path: String, maxPixelSize: CGFloat, scale: CGFloat) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(
            URL(fileURLWithPath: path) as CFURL,
            [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(max(maxPixelSize, 1).rounded(.up)),
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        let pointScale = max(scale, 1)
        return NSImage(cgImage: image,
                       size: NSSize(width: CGFloat(image.width) / pointScale,
                                    height: CGFloat(image.height) / pointScale))
    }
}
