import AppKit
import PasteboardKit
import Store
import SwiftUI

/// Seçili kartın büyük önizlemesi: Space ile açılır, şeritle aynı pencerede
/// şeridin üstünden yükselir (bkz. `StripContainerView`).
/// Kartın 162pt'lik penceresine sığmayan içeriği — tam görsel, bütün metin —
/// okunabilir boyutta gösterir. Metin seçilebilir: kart içinden bir parça
/// almak isteyen (issue #3'ün ikinci isteği) burada sürükleyip ⌘C yapar.
///
/// Kartta maskeli olan içerik burada da maskeli başlar. Önizleme ekranın
/// ortasında büyük ve dikkat çekici bir bölüm: omuz üstünden okumaya karşı
/// maskeliyor saklayan özellik, tam da burada boş verilemezdi.
///
/// Kendi yüzeyi yok: üstünde durduğu cam şeridinki. Genişliğini ve yüksekliğini
/// dışarıdan alıyor (`PreviewContent`) — ölçen kod aynı sayılarla pencereyi
/// büyütüyor.
struct ClipPreviewView: View {
    let clip: Clip
    /// Görsel klipler için pencere boyutuna göre önceden çözülmüş görsel
    /// (bkz. `PreviewImage`); diğer türlerde, ya da dosya artık diskte
    /// değilse nil.
    let image: NSImage?
    /// Görselin görünümdeki çerçevesi (nokta). Sütunun boyutu bundan
    /// türetildiği için görünüm aynı sayıyı kullanıyor — ikisi ayrılsa görsel
    /// ya kırpılır ya da etrafında boşluk kalırdı.
    let imageSize: CGSize?
    let onClose: () -> Void

    @State private var revealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            content
                .padding(.horizontal, PreviewLayout.contentPadding)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            footer
        }
        .glassText()
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text(clip.typeLabel)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .kerning(0.6)
                .foregroundStyle(Theme.label)
            if let source = clip.sourceName {
                Text(source)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.label.opacity(0.8))
                    .lineLimit(1)
            }
            Spacer()
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.label)
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.plain)
            .help("Close (Space)")
        }
        .padding(.horizontal, PreviewLayout.contentPadding)
        .padding(.top, 16)
        .padding(.bottom, 2)
    }

    /// Kısayolların kendiliğinden keşfedilmediği tek yer burası: bölüm
    /// açıldığında kullanıcı neye basacağını tek bakışta görmeli.
    private var footer: some View {
        HStack(spacing: 18) {
            hint("Space", "close")
            hint("↵", "paste")
            hint("⌘C", "copy")
        }
        .padding(.horizontal, PreviewLayout.contentPadding)
        .padding(.top, 2)
        .padding(.bottom, 16)
    }

    private func hint(_ key: String, _ action: String) -> some View {
        HStack(spacing: 5) {
            Text(key)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.label)
            Text(action)
                .font(.system(size: 11))
                .foregroundStyle(Theme.label.opacity(0.7))
        }
    }

    @ViewBuilder private var content: some View {
        if clip.kind == .image {
            imageView
        } else if clip.isSensitive, !revealed {
            maskedText
        } else {
            scrollView
        }
    }

    private var imageView: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: imageSize?.width, height: imageSize?.height)
            } else {
                // Budanmış görsel: kartın "artık saklanmıyor" dediği şeyin
                // büyük hâli de yalan söylemesin.
                Text("This image is no longer kept.")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.label)
                    .frame(maxWidth: .infinity, minHeight: 120, alignment: .center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private var maskedText: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(SensitivePatterns.mask(clip.text ?? ""))
                .font(.system(size: 15))
                .foregroundStyle(Theme.body)
            // Kartla aynı hareket: çift tık açığa çıkarır. Düğme, hareketi
            // bilmeyen için aynı kapı.
            Button("Reveal") { revealed = true }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.body)
                .padding(.horizontal, 12).padding(.vertical, 5)
                .controlSurface(Capsule(), fill: Theme.cardFillSelected,
                                stroke: Theme.cardStroke, interactive: true)
        }
        .onTapGesture(count: 2) { revealed = true }
    }

    private var scrollView: some View {
        ScrollView(.vertical) {
            Text(clip.text ?? "")
                .font(.system(size: 15))
                .foregroundStyle(Theme.body)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }
}
