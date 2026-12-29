import Vision
import CoreGraphics

struct StreetReading {
    var people = [CGRect]()
    var limit: Int?
    var unavailable = false
}

struct StreetVision {
    private var last = -Double.infinity
    private var previous = [CGRect]()
    private var sign: (value: Int, box: CGRect)?
    private var reading = StreetReading()

    mutating func scan(_ image: CGImage, time: Double) -> StreetReading {
        if time < last || time - last > 0.6 { self = StreetVision() }
        guard time - last >= 0.18 else { return reading }
        last = time
        let humans = VNDetectHumanRectanglesRequest()
        humans.upperBodyOnly = false
        let text = VNRecognizeTextRequest()
        text.recognitionLevel = .fast
        text.usesLanguageCorrection = false
        text.minimumTextHeight = 0.022
        text.recognitionLanguages = ["en-US"]
        do {
            try VNImageRequestHandler(cgImage: image, options: [:]).perform([humans, text])
        } catch {
            previous = []; sign = nil; reading = StreetReading(unavailable: true)
            return reading
        }
        let boxes = (humans.results ?? []).filter { $0.confidence >= 0.65 }.map { observation in
            let b = observation.boundingBox
            return CGRect(x: b.minX, y: 1-b.maxY, width: b.width, height: b.height)
        }
        reading = StreetReading()
        reading.people = boxes.filter { box in previous.contains { Decoder.iou(box, $0) > 0.28 } }
        previous = boxes
        var candidate: (value: Int, box: CGRect)?
        for observation in (text.results ?? []).prefix(40) {
            let b = observation.boundingBox
            guard b.midY > 0.36, b.width < 0.25,
                  let best = observation.topCandidates(1).first, best.confidence >= 0.75,
                  let number = SignCheck.value(best.string), Self.rim(image, b) else { continue }
            if candidate != nil { candidate = nil; break }
            candidate = (number,b)
        }
        if let candidate, let sign, candidate.value == sign.value, Decoder.iou(candidate.box, sign.box) > 0.25 {
            reading.limit = candidate.value
        }
        sign = candidate
        return reading
    }

    private static func rim(_ image: CGImage, _ b: CGRect) -> Bool {
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let side = max(w*b.width, h*b.height)*2.8
        let area = CGRect(x: b.midX*w-side/2, y: (1-b.midY)*h-side/2, width: side, height: side).integral
        guard CGRect(x: 0,y: 0,width: w,height: h).contains(area), let crop = image.cropping(to: area),
              let context = CGContext(data: nil, width: 96, height: 96, bitsPerComponent: 8, bytesPerRow: 384,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue),
              let bytes = context.data?.assumingMemoryBound(to: UInt8.self) else { return false }
        context.draw(crop, in: CGRect(x: 0,y: 0,width: 96,height: 96))
        return SignCheck.hasRim { x,y in
            let i = (y*96+x)*4
            let r = Int(bytes[i])
            return r > 105 && r > Int(bytes[i+1])+45 && r > Int(bytes[i+2])+40
        }
    }
}
