import PencilKit
import UIKit

enum ThumbnailRenderer {
    static let paperBackgroundColor = UIColor(red: 0.992, green: 0.988, blue: 0.976, alpha: 1.0)
    static let marginLineColor = UIColor(red: 0.86, green: 0.45, blue: 0.40, alpha: 0.25)

    static func renderThumbnailData(
        for document: NoteDocument,
        repository: NoteRepository,
        outputSize: CGSize = CGSize(width: 400, height: 280)
    ) -> Data? {
        let sourceWidth = max(CGFloat(document.metadata.canvasWidth), 390)
        let aspectRatio = outputSize.height / outputSize.width
        let sourceHeight = sourceWidth * aspectRatio
        let sourceRect = CGRect(x: 0, y: 0, width: sourceWidth, height: sourceHeight)
        let scale = outputSize.width / sourceWidth

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: outputSize, format: format)
        let image = renderer.image { context in
            let cgContext = context.cgContext
            paperBackgroundColor.setFill()
            cgContext.fill(CGRect(origin: .zero, size: outputSize))

            // Subtle margin rule
            cgContext.saveGState()
            marginLineColor.setStroke()
            cgContext.setLineWidth(1.0)
            let marginX = 36 * scale
            cgContext.move(to: CGPoint(x: marginX, y: 0))
            cgContext.addLine(to: CGPoint(x: marginX, y: outputSize.height))
            cgContext.strokePath()
            cgContext.restoreGState()

            // Photos
            for photo in document.photoBlocks.sorted(by: { $0.zIndex < $1.zIndex }) {
                let frame = photo.frame.cgRect
                guard frame.intersects(sourceRect) else { continue }
                let imgURL = repository.imageURL(filename: photo.imageFilename, forNote: document.metadata.id)
                guard let uiImage = UIImage(contentsOfFile: imgURL.path) else { continue }
                let drawRect = CGRect(
                    x: frame.origin.x * scale,
                    y: frame.origin.y * scale,
                    width: frame.size.width * scale,
                    height: frame.size.height * scale
                )
                cgContext.saveGState()
                let clipPath = UIBezierPath(roundedRect: drawRect, cornerRadius: 4)
                clipPath.addClip()
                uiImage.draw(in: aspectRect(for: uiImage.size, inside: drawRect, mode: photo.contentMode))
                cgContext.restoreGState()
            }

            // PencilKit Ink (rendered in light mode so dark strokes stay visible on paper)
            let drawing = document.decodedDrawing()
            if !drawing.strokes.isEmpty {
                var inkImage: UIImage?
                UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
                    inkImage = drawing.image(from: sourceRect, scale: scale)
                }
                inkImage?.draw(in: CGRect(origin: .zero, size: outputSize))
            }

            // Typed Text Blocks
            for block in document.textBlocks.sorted(by: { $0.zIndex < $1.zIndex }) {
                let frame = block.frame.cgRect
                guard frame.intersects(sourceRect), !block.text.isEmpty else { continue }
                let drawRect = CGRect(
                    x: frame.origin.x * scale,
                    y: frame.origin.y * scale,
                    width: frame.size.width * scale,
                    height: frame.size.height * scale
                )
                let fontWeight: UIFont.Weight = block.fontStyle.isBold ? .semibold : .regular
                let font = UIFont.systemFont(ofSize: max(block.fontStyle.pointSize * scale, 6), weight: fontWeight)
                let attributes: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: UIColor(white: 0.12, alpha: 1.0)
                ]
                (block.text as NSString).draw(
                    with: drawRect,
                    options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                    attributes: attributes,
                    context: nil
                )
            }
        }

        return image.pngData()
    }

    private static func aspectRect(for imageSize: CGSize, inside targetRect: CGRect, mode: PhotoFillMode) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0, targetRect.width > 0, targetRect.height > 0 else {
            return targetRect
        }
        let widthRatio = targetRect.width / imageSize.width
        let heightRatio = targetRect.height / imageSize.height
        let ratio = (mode == .fill) ? max(widthRatio, heightRatio) : min(widthRatio, heightRatio)
        let scaledWidth = imageSize.width * ratio
        let scaledHeight = imageSize.height * ratio
        return CGRect(
            x: targetRect.midX - scaledWidth / 2,
            y: targetRect.midY - scaledHeight / 2,
            width: scaledWidth,
            height: scaledHeight
        )
    }
}
