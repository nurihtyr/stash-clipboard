import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import StashCore

// `lockFocus` tabanlı üretimden ImageIO'ya geçişte korunması gereken üç
// sözleşme: uzun kenar sınırı, küçük görsellerin büyütülmemesi ve bozuk
// veride sessiz nil.

private func solidPNG(width: Int, height: Int) -> Data {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(red: 0.6, green: 0.3, blue: 0.9, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let output = NSMutableData()
    let destination = CGImageDestinationCreateWithData(
        output, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    CGImageDestinationFinalize(destination)
    return output as Data
}

private func pixelSize(ofJPEG data: Data) -> (width: Int, height: Int)? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
    return (image.width, image.height)
}

@Test func longEdgeIsBroughtDownToTheLimitAndAspectRatioIsKept() throws {
    let jpeg = try #require(ThumbnailGenerator.makeJPEG(from: solidPNG(width: 1200, height: 800)))
    let size = try #require(pixelSize(ofJPEG: jpeg))
    #expect(size.width == 300)
    #expect(size.height == 200)
}

@Test func theLimitAppliesToTheLongEdgeWhicheverItIs() throws {
    let portrait = try #require(ThumbnailGenerator.makeJPEG(from: solidPNG(width: 400, height: 1600)))
    let size = try #require(pixelSize(ofJPEG: portrait))
    #expect(size.height == 300)
    #expect(size.width == 75)
}

@Test func smallImagesAreNeverUpscaled() throws {
    // Kartta küçük bir simgeyi bulanıklaştırarak büyütmek, orijinalini
    // göstermekten kötü.
    let jpeg = try #require(ThumbnailGenerator.makeJPEG(from: solidPNG(width: 10, height: 20)))
    let size = try #require(pixelSize(ofJPEG: jpeg))
    #expect(size.width == 10)
    #expect(size.height == 20)
}

@Test func undecodableDataYieldsNilInsteadOfThrowing() {
    #expect(ThumbnailGenerator.makeJPEG(from: Data([1, 2, 3, 4, 5])) == nil)
    #expect(ThumbnailGenerator.makeJPEG(from: Data()) == nil)
}
