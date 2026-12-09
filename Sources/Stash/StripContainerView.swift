import StashCore
import SwiftUI

/// Şerit penceresinin kök görünümü: altta şerit, üstte (açıkken) seçili kartın
/// büyük önizlemesi.
///
/// Camın sahibi bu görünüm. İki bölüm aynı yüzeyin üstünde: önizleme ayrı bir
/// pencere olsaydı camı o pencerenin klavye odağına bağlı soluyordu
/// (bkz. `PreviewPresenter`). Pencere büyürken alt kenarı yerinde kaldığı
/// için şerit hiç kımıldamıyor, önizleme şeridin üstünden yükseliyor.
struct StripContainerView: View {
    @ObservedObject var model: StripModel
    @ObservedObject var preview: PreviewPresenter

    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: 16, topTrailingRadius: 16)
    }

    var body: some View {
        VStack(spacing: 0) {
            if let content = preview.content {
                ClipPreviewView(clip: content.clip, image: content.image, imageSize: content.imageSize) {
                    preview.close()
                }
                // Kimliğe bağlı: kart değişince görünüm yeniden kuruluyor.
                // Durum kalsaydı bir kartta "Reveal" denmiş olması sıradaki
                // maskeli kartı da açık gösterirdi.
                .id(content.clip.id)
                .frame(width: content.width, height: content.height)
                .frame(maxWidth: .infinity)
                Rectangle()
                    .fill(Color.white.opacity(0.12))
                    .frame(height: PreviewLayout.dividerHeight)
            }
            StripView(model: model)
                .frame(height: Theme.stripHeight)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .panelSurface(shape)
        // Cam kenarında ışık çizgisi zaten var; eski sistemdeki düz dolguda
        // üst kenarı ayran ince çizgi kaldı.
        .overlay(alignment: .top) {
            if #unavailable(macOS 26.0) {
                Rectangle().fill(Color.white.opacity(0.16)).frame(height: 1)
            }
        }
        .clipShape(shape)
        .withDarkGlassScheme()
    }
}
