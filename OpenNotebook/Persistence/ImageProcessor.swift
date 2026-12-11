import UIKit

enum ImageProcessor {
    static let maxLongEdge: CGFloat = 2400
    static let jpegCompressionQuality: CGFloat = 0.85

    static func normalizedJPEGData(from image: UIImage) -> Data? {
        let resized = downscaledImage(image, maxLongEdge: maxLongEdge)
        return resized.jpegData(compressionQuality: jpegCompressionQuality)
    }

    static func downscaledImage(_ image: UIImage, maxLongEdge: CGFloat) -> UIImage {
        let originalSize = image.size
        guard originalSize.width > 0, originalSize.height > 0 else { return image }

        let currentLongEdge = max(originalSize.width, originalSize.height)
        let scaleFactor = currentLongEdge > maxLongEdge ? (maxLongEdge / currentLongEdge) : 1.0
        let targetSize = CGSize(
            width: floor(originalSize.width * scaleFactor),
            height: floor(originalSize.height * scaleFactor)
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: targetSize))
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}
