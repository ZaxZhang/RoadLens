import AVFoundation
import CoreImage
import CoreText

/// Camera frame queue only. The vision pipeline always sees the original, unmarked image.
final class VideoStamp {
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let colorSpace = CGColorSpaceCreateDeviceRGB()
    private let formatter: DateFormatter = {
        let value = DateFormatter()
        value.locale = Locale(identifier: "en_US_POSIX")
        value.calendar = Calendar(identifier: .gregorian)
        value.timeZone = .autoupdatingCurrent
        value.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return value
    }()
    private var cached: (second: Int, height: Int, label: CIImage)?

    func render(_ source: CVPixelBuffer, to target: CVPixelBuffer, date: Date) -> Bool {
        let height = CVPixelBufferGetHeight(source)
        let second = Int(date.timeIntervalSince1970)
        if cached?.second != second || cached?.height != height {
            guard let label = label(for: date, height: height) else { return false }
            cached = (second, height, label)
        }
        guard let label = cached?.label else { return false }
        let frame = CIImage(cvPixelBuffer: source)
        context.render(label.composited(over: frame), to: target, bounds: frame.extent, colorSpace: colorSpace)
        return true
    }

    private func label(for date: Date, height: Int) -> CIImage? {
        let size = CGFloat(height) / 32
        let font = CTFontCreateWithName("Menlo-Bold" as CFString, size, nil)
        let text = NSAttributedString(string: formatter.string(from: date), attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: 1)
        ])
        let line = CTLineCreateWithAttributedString(text)
        let width = ceil(CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)) + size)
        let box = CGRect(x: 0, y: 0, width: width, height: ceil(size * 1.6))
        guard let bitmap = CGContext(data: nil, width: Int(width), height: Int(box.height),
                                     bitsPerComponent: 8, bytesPerRow: 0, space: colorSpace,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        bitmap.setFillColor(CGColor(gray: 0, alpha: 0.68))
        bitmap.fill(box)
        bitmap.textPosition = CGPoint(x: size / 2, y: (box.height - CTFontGetAscent(font) + CTFontGetDescent(font)) / 2)
        CTLineDraw(line, bitmap)
        guard let image = bitmap.makeImage() else { return nil }
        let inset = round(size * 0.7)
        return CIImage(cgImage: image).transformed(by: CGAffineTransform(translationX: inset, y: inset))
    }
}
