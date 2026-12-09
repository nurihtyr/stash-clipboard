import AppKit
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Stash

// Önizleme penceresinin konum ve boyut hesabı. İkisi de saf fonksiyon:
// gerçek ekran ya da pencere kurmadan, kağıt üstünde doğrulanabiliyor.

private let screen = NSRect(x: 0, y: 40, width: 1512, height: 942) // Dock'lu görünür alan
private let strip = NSRect(x: 0, y: 40, width: 1512, height: 303)

@Test func thePreviewSitsDirectlyAboveTheStripCenteredOnIt() throws {
    let frame = previewFrame(contentSize: CGSize(width: 520, height: 300), stripFrame: strip, visibleArea: screen)
    #expect(frame.width == 520)
    #expect(frame.height == 300)
    #expect(frame.minY == strip.maxY + PreviewLayout.gapAboveStrip)
    #expect(frame.midX == strip.midX)
}

@Test func thePreviewStaysInsideTheVisibleAreaWhenContentIsTooTall() {
    let frame = previewFrame(contentSize: CGSize(width: 520, height: 5_000), stripFrame: strip, visibleArea: screen)
    let available = screen.maxY - strip.maxY - PreviewLayout.gapAboveStrip
    #expect(frame.height == available)
    #expect(frame.maxY <= screen.maxY)
}

@Test func thePreviewIsKeptOnScreenWhenTheStripIsNotCentered() {
    // İkinci monitörde dar bir alan: şerit ortalanamayacak kadar geniş bir
    // önizleme isterse pencere sol kenardan taşmamalı.
    let narrow = NSRect(x: 1512, y: 0, width: 400, height: 800)
    let stripThere = NSRect(x: 1512, y: 0, width: 400, height: 303)
    let frame = previewFrame(contentSize: CGSize(width: 520, height: 300), stripFrame: stripThere, visibleArea: narrow)
    #expect(frame.minX >= narrow.minX)
    #expect(frame.maxX <= narrow.maxX)
    #expect(frame.width == 400)
}

@Test func withNoRoomAboveTheStripThePreviewFallsBackToTheMiddleOfTheScreen() {
    let veryShort = NSRect(x: 0, y: 0, width: 1512, height: 303)
    let stripThere = NSRect(x: 0, y: 0, width: 1512, height: 280)
    let frame = previewFrame(contentSize: CGSize(width: 520, height: 300), stripFrame: stripThere, visibleArea: veryShort)
    #expect(frame.midY == veryShort.midY)
}

@Test func limitsNeverExceedTheAreaAboveTheStripOrTheScreensShare() {
    let limits = PreviewLayout.limits(visibleArea: screen, stripFrame: strip)
    #expect(limits.height == screen.maxY - strip.maxY - PreviewLayout.gapAboveStrip)
    #expect(limits.width == (1512 * PreviewLayout.maximumFractionOfVisibleArea).rounded(.down))

    let tallScreen = NSRect(x: 0, y: 0, width: 1512, height: 2_400)
    let tallLimits = PreviewLayout.limits(visibleArea: tallScreen, stripFrame: strip)
    #expect(tallLimits.height == (2_400 * PreviewLayout.maximumFractionOfVisibleArea).rounded(.down))
}

// MARK: - Görsel boyutu

@Test func aLargeImageIsScaledDownKeepingItsAspectRatio() {
    let size = previewImageSize(pixelSize: CGSize(width: 3024, height: 1964),
                                limits: CGSize(width: 1_000, height: 600))
    #expect(size == CGSize(width: 924, height: 600))
}

@Test func aSmallImageIsEnlargedUpToTheMinimumButNeverPastTheLimits() {
    let icon = previewImageSize(pixelSize: CGSize(width: 40, height: 40), limits: CGSize(width: 800, height: 600))
    #expect(icon == CGSize(width: PreviewLayout.minimumImageLongEdge, height: PreviewLayout.minimumImageLongEdge))

    // Sınırlar asgariden de dar: büyütme sınırı aşamaz.
    let squeezed = previewImageSize(pixelSize: CGSize(width: 40, height: 40), limits: CGSize(width: 100, height: 100))
    #expect(squeezed == CGSize(width: 100, height: 100))
}

@Test func anUndecodableImageHasNoSize() {
    #expect(previewImageSize(pixelSize: .zero, limits: CGSize(width: 800, height: 600)) == .zero)
}

// MARK: - Görsel başlığı okuma

private func writePNG(width: Int, height: Int) throws -> URL {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(red: 0.2, green: 0.4, blue: 0.6, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("stash-preview-\(UUID().uuidString).png")
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    CGImageDestinationFinalize(destination)
    return url
}

@Test func pixelSizeReadsTheHeaderWithoutDecodingTheImage() throws {
    let url = try writePNG(width: 640, height: 480)
    defer { try? FileManager.default.removeItem(at: url) }
    #expect(PreviewImage.pixelSize(ofFile: url.path) == CGSize(width: 640, height: 480))
}

@Test func pixelSizeIsNilForAFileThatIsNotAnImage() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("stash-preview-\(UUID().uuidString).txt")
    try "not an image".write(to: url, atomically: true, encoding: .utf8)
    defer { try? FileManager.default.removeItem(at: url) }
    #expect(PreviewImage.pixelSize(ofFile: url.path) == nil)
    #expect(PreviewImage.pixelSize(ofFile: "/nonexistent/stash-\(UUID().uuidString).png") == nil)
}

@Test func loadingDecodesAtMostTheRequestedPixelSize() throws {
    let url = try writePNG(width: 640, height: 480)
    defer { try? FileManager.default.removeItem(at: url) }
    let image = try #require(PreviewImage.load(url.path, maxPixelSize: 320, scale: 2))
    // Piksel boyutu istenen sınırı aşmaz; nokta boyutu ölçeğe orantılı.
    let representation = try #require(image.representations.first)
    #expect(max(representation.pixelsWide, representation.pixelsHigh) <= 320)
    #expect(image.size == CGSize(width: CGFloat(representation.pixelsWide) / 2,
                                height: CGFloat(representation.pixelsHigh) / 2))
    #expect(PreviewImage.load("/nonexistent/stash-\(UUID().uuidString).png", maxPixelSize: 300, scale: 2) == nil)
}
