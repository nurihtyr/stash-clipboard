import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Kart, orijinal ekran görüntüsünü tam çözünürlükte açmasın diye ayrı, küçük
/// bir JPEG üretir — bkz. Task 10 fix round 1: LazyHStack sadece kaç kartın
/// kurulacağını sınırlıyordu, her kartın kendi maliyetini değil. Üretim
/// başarısız olursa çağıran orijinali diskte bırakmaya devam eder; küçük
/// resim kayıptan asla klibin kendisini götürmez.
///
/// ImageIO ile üretiliyor. Eskiden `NSImage.lockFocus` ile bir `NSImage`'ın
/// içine çiziliyordu; o yöntem çözünürlük bağımsız çizimle uyumsuz olduğu
/// için 10.6'dan beri kullanımdan kalkmış (dağıtım hedefimizden eski olduğu
/// için derleyici hiç uyarmadı). ImageIO ayrıca EXIF yönelimini kendisi
/// uyguluyor ve görselin renk profilini koruyor.
enum ThumbnailGenerator {
    /// Kartın görsel alanı ~138×150pt; Retina için uzun kenarda bunun
    /// yaklaşık iki katını (300pt) hedefliyoruz. Zaten daha küçük olan
    /// görseller büyütülmez.
    static func makeJPEG(from data: Data, maxLongEdge: CGFloat = 300) -> Data? {
        // Önbellek kapalı: kaynak yalnızca küçük resmi üretmek için bir kez
        // okunacak, tam çözünürlüklü bir kopyasını bellekte tutmak israf.
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else {
            return nil
        }
        let thumbnailOptions = [
            // Görselin içine gömülü EXIF küçük resmini değil, görselin
            // kendisini esas al.
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            // Yönelimi uygula: döndürülmüş bir fotoğraf karta yan yatmış düşmesin.
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(maxLongEdge.rounded(.up)),
        ] as CFDictionary
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions) else {
            return nil
        }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, thumbnail,
                                   [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }
}
