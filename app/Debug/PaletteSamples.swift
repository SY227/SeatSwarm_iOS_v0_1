import UIKit

/// Save the exact pages uploaded to SpriteKit. The host also checks the final
/// composited captures, including animated scenery and environmental lighting.
enum PaletteSamples {
    static func export(_ venue: Venue, images: [String: UIImage]) {
        guard ProcessInfo.processInfo.arguments.contains("-qaTour"),
            let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        else { return }
        let layers = [("shellBack", "interior"), ("shellFront", "glass"), ("pavement", "exterior")]
        for (key, kind) in layers {
            guard let image = images[key] else { continue }
            let url = root.appendingPathComponent("Palette-" + venue.rawValue + "-" + kind + ".png")
            if FileManager.default.fileExists(atPath: url.path) { continue }
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.opaque = false
            format.preferredRange = .standard
            let scale = 560 / max(image.size.width, image.size.height)
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let sample = UIGraphicsImageRenderer(size: size, format: format).pngData { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }
            try? sample.write(to: url, options: .atomic)
        }
    }
}
