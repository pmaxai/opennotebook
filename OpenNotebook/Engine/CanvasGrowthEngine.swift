import CoreGraphics
import Foundation

struct CanvasGrowthEngine: Sendable {
    let bottomBuffer: CGFloat
    let growthIncrement: CGFloat
    let minimumBaseHeight: CGFloat
    let minimumDrawnPhotoSide: CGFloat
    let defaultPhotoSize: CGSize
    let edgePadding: CGFloat

    init(
        bottomBuffer: CGFloat = 450,
        growthIncrement: CGFloat = 800,
        minimumBaseHeight: CGFloat = 1200,
        minimumDrawnPhotoSide: CGFloat = 44,
        defaultPhotoSize: CGSize = CGSize(width: 240, height: 180),
        edgePadding: CGFloat = 16
    ) {
        self.bottomBuffer = bottomBuffer
        self.growthIncrement = growthIncrement
        self.minimumBaseHeight = minimumBaseHeight
        self.minimumDrawnPhotoSide = minimumDrawnPhotoSide
        self.defaultPhotoSize = defaultPhotoSize
        self.edgePadding = edgePadding
    }

    func requiredHeight(
        currentHeight: CGFloat,
        viewportHeight: CGFloat,
        contentMaxY: CGFloat
    ) -> CGFloat {
        let safeViewport = max(viewportHeight, 600)
        let minimumHeight = max(safeViewport * 1.5, minimumBaseHeight)
        let desiredHeight = max(minimumHeight, contentMaxY + bottomBuffer)

        if desiredHeight <= max(currentHeight, minimumHeight) {
            return max(currentHeight, minimumHeight)
        }

        let steps = ceil(desiredHeight / growthIncrement)
        return max(minimumHeight, steps * growthIncrement)
    }

    func normalizedPhotoRect(from rawRect: CGRect, canvasWidth: CGFloat, canvasHeight: CGFloat) -> CGRect {
        let standardized = rawRect.standardized
        let safeWidth = max(canvasWidth, 200)
        let safeHeight = max(canvasHeight, minimumBaseHeight)
        let maxAllowedWidth = max(minimumDrawnPhotoSide, safeWidth - edgePadding * 2)

        var rect: CGRect
        if standardized.width < minimumDrawnPhotoSide || standardized.height < minimumDrawnPhotoSide {
            let targetWidth = min(defaultPhotoSize.width, maxAllowedWidth)
            let targetHeight = defaultPhotoSize.height
            let centerX = standardized.midX
            let centerY = standardized.midY
            rect = CGRect(
                x: centerX - targetWidth / 2,
                y: centerY - targetHeight / 2,
                width: targetWidth,
                height: targetHeight
            )
        } else {
            rect = standardized
            rect.size.width = min(rect.size.width, maxAllowedWidth)
            rect.size.height = max(rect.size.height, minimumDrawnPhotoSide)
        }

        rect.origin.x = min(max(rect.origin.x, edgePadding), safeWidth - edgePadding - rect.width)
        rect.origin.y = max(rect.origin.y, edgePadding)
        if rect.maxY > safeHeight - edgePadding {
            rect.origin.y = max(edgePadding, rect.origin.y)
        }
        return rect.integral
    }
}
