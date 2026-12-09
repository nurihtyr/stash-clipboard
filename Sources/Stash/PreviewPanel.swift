import AppKit
import ImageIO
import StashCore
import Store
import SwiftUI
import UniformTypeIdentifiers

/// Seçili kartın büyük önizlemesi — şeridin üstünde açılan ikinci pencere.
///
/// Şerit paneliyle aynı üç ayar ve aynı gerekçe (bkz. `StripPanel`):
/// `.nonactivatingPanel` öndeki uygulamayı önde tutar, `canJoinAllSpaces` ve
/// `fullScreenAuxiliary` paneli kullanıcının baktığı yerde tutar. Odak geri
/// verme burada da aynı derecede kritik: ↵ ile yapıştırırken bu pencere de
/// şeritle birlikte kapanmalı, yoksa sentetik ⌘V önizlemeye düşer.
///
/// Şeridin ÇOCUK penceresi olarak açılıyor: şeritle birlikte gidiyor, şerit
/// kapanınca o da kapanıyor.
final class PreviewPanel: NSPanel {
    /// Space, Esc, ↵ ve ⌘C. `.copy` yalnızca kopyalanabilir bir metin SEÇİMİ
    /// yokken gelir: seçim varsa panel onu kopyalayıp tuşu yutuyor
    /// (bkz. `sendEvent`).
    var onCommand: ((PreviewCommand) -> Void)?

    /// ⌘C'de metin seçiminin yazıldığı pano. Gerçek uygulama için panonun
    /// kendisi; testler kendi panolarını veriyor (bkz. PanelKeyRoutingTests).
    private let selectionPasteboard: NSPasteboard

    private static let previewBehavior: NSWindow.CollectionBehavior =
        [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]

    init(contentView view: NSView, selectionPasteboard: NSPasteboard = .general) {
        self.selectionPasteboard = selectionPasteboard
        super.init(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
                   styleMask: [.nonactivatingPanel, .borderless],
                   backing: .buffered, defer: false)
        self.contentView = view
        isFloatingPanel = true
        level = .floating
        collectionBehavior = Self.previewBehavior
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isMovable = false
        animationBehavior = .none
        // Pencere açılıp kapanıyor ama nesne yaşıyor (AppDelegate elinde
        // tutuyor); varsayılan davranış kapanışta serbest bırakırdı.
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { true }

    /// Tuşlar yanıt zincirine düşmeden ÖNCE buraya geliyor.
    ///
    /// Önizlemedeki metin seçilebilir; seçilince metnin görünümü ilk
    /// yanıtlayıcı oluyor ve Space ile Esc'i yutuyordu — önizleme kapanmıyordu.
    /// Eşleyebildiğimiz tuşlar bu yüzden burada, zincirden önce işleniyor.
    override func sendEvent(_ event: NSEvent) {
        guard event.type == .keyDown,
              let command = previewCommand(keyCode: event.keyCode,
                                           modifiers: event.modifierFlags) else {
            super.sendEvent(event)
            return
        }
        if command == .copy, copyTextSelection(to: selectionPasteboard) { return }
        onCommand?(command)
        // İşlenen tuş bilerek yutuluyor: öndeki uygulamaya sızarsa kullanıcı
        // bakmadığı bir belgeye yazılmış görürdü.
    }

    override func cancelOperation(_ sender: Any?) { onCommand?(.close) }

    /// İçeriği takar ve şeridin üstünde konumlandırır.
    func present(contentView view: NSView, size: CGSize, above strip: NSWindow, on screen: NSScreen) {
        contentView = view
        setFrame(previewFrame(contentSize: size, stripFrame: strip.frame,
                              visibleArea: screen.visibleFrame), display: false)
        if strip.childWindows?.contains(self) != true {
            strip.addChildWindow(self, ordered: .above)
        }
        makeKeyAndOrderFront(nil)
    }

    /// Kapatır ama nesneyi yaşatır; bir sonraki Space aynı pencerede açılır.
    func dismiss() {
        orderOut(nil)
        parent?.removeChildWindow(self)
    }
}

/// Önizlemenin ölçüleri. Tek yerde: pencereyi boyutlayan kod da görünümü
/// çizen kod da buradan okuyor.
enum PreviewLayout {
    /// Metin kartları için sabit genişlik: kısa metin de uzun metin de aynı
    /// genişlikte açılır, yükseklik içeriğe göre değişir.
    static let textWidth: CGFloat = 520
    /// İçerikle pencere kenarı arasındaki boşluk (`ClipPreviewView`'da aynı).
    static let contentPadding: CGFloat = 22
    /// Önizlemenin amacı büyütmek: kartta küçük kalan bir simge burada en az
    /// bu kadar uzun kenarla görünür.
    static let minimumImageLongEdge: CGFloat = 160
    /// Pencere ekranın görünen alanının bu kesrini aşamaz.
    static let maximumFractionOfVisibleArea: CGFloat = 0.7
    /// Şeritle önizleme arasındaki boşluk.
    static let gapAboveStrip: CGFloat = 12
    /// Şeridin üstünde bu kadar yükseklik bile yoksa önizleme ekranın ortasına
    /// düşer (alçak, yatay dar ekranlar).
    static let minimumUsableHeight: CGFloat = 120

    /// Şu an kullanılabilecek en büyük pencere boyutu.
    static func limits(visibleArea: NSRect, stripFrame: NSRect) -> CGSize {
        let aboveStrip = max(visibleArea.maxY - stripFrame.maxY - gapAboveStrip, 0)
        return CGSize(
            width: (visibleArea.width * maximumFractionOfVisibleArea).rounded(.down),
            height: min(aboveStrip, visibleArea.height * maximumFractionOfVisibleArea).rounded(.down))
    }
}

/// Önizleme penceresinin sahibi: açar, boyutlar, kapatır.
///
/// `AppDelegate`'ten ayrı: pencereyi boyutlayıp konumlandıran bu mantık
/// gerçek bir pencereyle, uygulamayı açmadan denenebilsin diye. Komutlar
/// (kapat, yapıştır, kopyala) yine sahibine gidiyor — ne zaman yapıştırılacağını
/// ve ne zaman ses çalınacağını o biliyor.
@MainActor
final class PreviewPresenter {
    private var panel: PreviewPanel?
    /// Penceredeki tuşlar için. `.copy` yalnızca kopyalanabilir bir metin
    /// seçimi yokken gelir (bkz. `PreviewPanel.sendEvent`).
    var onCommand: ((PreviewCommand) -> Void)?

    var isShowing: Bool { panel?.isVisible == true }

    /// `clip`in büyük önizlemesini şeridin üstünde açar.
    ///
    /// Boyut içeriğe göre ve iki adımda: önce görünümün süsleri (başlık, ipucu
    /// satırı, boşluklar) ölçülür, görsel süsler çıkınca kalan yeri alır.
    /// Sayılar iki yerde yazılı olsaydı pencere ile görünüm birbirinden
    /// sapar, görsel ya kırpılır ya da etrafında boşluk kalırdı.
    func show(clip: Clip, above strip: NSWindow, on screen: NSScreen) {
        let limits = PreviewLayout.limits(visibleArea: screen.visibleFrame, stripFrame: strip.frame)

        var image: NSImage?
        var imageSize: CGSize?
        if clip.kind == .image {
            let decorations = previewIdealSize(
                ClipPreviewView(clip: clip, image: nil, imageSize: .zero, onClose: {}))
            let pixels = (clip.imagePath ?? clip.thumbPath).flatMap(PreviewImage.pixelSize(ofFile:)) ?? .zero
            let available = CGSize(width: limits.width - decorations.width,
                                   height: limits.height - decorations.height)
            imageSize = previewImageSize(pixelSize: pixels, limits: available)
            if let path = clip.imagePath ?? clip.thumbPath, let imageSize,
               imageSize.width > 0, imageSize.height > 0 {
                // Uzun kenar ekranın ölçeğiyle çarpılıyor: Retina'da aynı
                // nokta boyutu iki katı piksel demek, bulanık görünmesin.
                let longest = max(imageSize.width, imageSize.height)
                image = PreviewImage.load(path, maxPixelSize: longest * screen.backingScaleFactor,
                                          scale: screen.backingScaleFactor)
            }
        }

        let view = ClipPreviewView(clip: clip, image: image, imageSize: imageSize) { [weak self] in
            self?.close()
        }
        // Metin sabit genişlikte satırlara yayılıp ölçülür; görsel kendi
        // çerçevesiyle gelir. Sınır her ikisinde `limits`.
        let size = previewWindowSize(view, wrappingAtWidth: clip.kind == .image ? nil : PreviewLayout.textWidth,
                                     limits: limits)
        // Çok kısa bir metin minicik bir pencere açmasın.
        let width = clip.kind == .image ? size.width : max(size.width, 280)

        let preview = panel ?? makePanel()
        panel = preview
        preview.present(contentView: NSHostingView(rootView: view),
                        size: CGSize(width: width, height: size.height), above: strip, on: screen)
    }

    /// Kapatır. `restoreKeyTo` verilirse odağı oraya döner — önizleme key
    /// window'du, şerit döndürülmezse ok tuşları ve arama çalışmazdı.
    func close(restoringKeyTo window: NSWindow? = nil) {
        guard let panel, panel.isVisible else { return }
        panel.dismiss()
        window?.makeKey()
    }

    private func makePanel() -> PreviewPanel {
        let panel = PreviewPanel(contentView: NSView())
        panel.onCommand = { [weak self] command in self?.onCommand?(command) }
        return panel
    }
}

/// Önizleme penceresinin çerçevesi: şeridin hemen üstünde, şeritle aynı
/// eksende ortalanmış, ekranın görünür alanından taşmayan.
///
/// Ayrı ve saf: gerçek pencere ya da ekran kurmadan test edilebilsin diye.
func previewFrame(contentSize: CGSize, stripFrame: NSRect, visibleArea: NSRect) -> NSRect {
    let width = min(contentSize.width, visibleArea.width)
    let x = min(max(stripFrame.midX - width / 2, visibleArea.minX), visibleArea.maxX - width)
    let aboveStrip = visibleArea.maxY - stripFrame.maxY - PreviewLayout.gapAboveStrip
    guard aboveStrip >= PreviewLayout.minimumUsableHeight else {
        return NSRect(x: visibleArea.midX - width / 2,
                      y: visibleArea.midY - min(contentSize.height, visibleArea.height) / 2,
                      width: width, height: min(contentSize.height, visibleArea.height))
    }
    // Yükseklik şeridin üstündeki yere sığdırılır: `limits` zaten bunu yapıyor
    // ama bu fonksiyon tek başına da doğru olmalı, çağıranın ölçüye güvenmek
    // zorunda değil.
    return NSRect(x: x, y: stripFrame.maxY + PreviewLayout.gapAboveStrip,
                  width: width, height: min(contentSize.height, aboveStrip))
}

/// Görsel klibin pencere boyutu: en boy oranı korunarak sınırlara sığar;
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

/// Önizleme penceresinin boyutu: içeriğin SABİT bir genişlikte yarattığı yükseklik.
///
/// `fittingSize` görünümün İDEAL boyutunu verir; uzun bir metnin ideali tek
/// satırdır, yani sınırsız genişlik. Oysa pencereyi ilgilendiren soru "bu
/// metin 520pt'de kaç satıra yayılıyor?". `MeasuredAtWidth` bunu ölçer ve
/// sonucu kendi ideali olarak bildirir; ölçümü yapan tek yer yine SwiftUI'nin
/// kendisi, ayrı bir satır sayma yok.
@MainActor
func previewWindowSize<V: View>(_ view: V, wrappingAtWidth width: CGFloat? = nil,
                                limits: CGSize) -> CGSize {
    let ideal = width.map { previewIdealSize(view.measured(atWidth: $0)) } ?? previewIdealSize(view)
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
