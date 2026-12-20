import UIKit

enum ImageUtils {
    static func compressForGemini(_ image: UIImage, maxDimension: CGFloat = 1280, quality: CGFloat = 0.72) -> Data? {
        let size = image.size
        guard size.width > 0, size.height > 0 else {
            return image.jpegData(compressionQuality: quality)
        }

        let longestSide = max(size.width, size.height)
        let targetImage: UIImage

        if longestSide > maxDimension {
            let scale = maxDimension / longestSide
            let newSize = CGSize(width: size.width * scale, height: size.height * scale)
            let renderer = UIGraphicsImageRenderer(size: newSize)
            targetImage = renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: newSize))
            }
        } else {
            targetImage = image
        }

        return targetImage.jpegData(compressionQuality: quality)
    }

    static func compressDataForGemini(_ data: Data) -> Data {
        guard let image = UIImage(data: data),
              let compressed = compressForGemini(image) else {
            return data
        }
        return compressed
    }
}
