import AVFoundation
import CoreImage

/// Write an actual H.264 movie from flat grey video and inspect decoded pixels.
@main
enum CheckRecording {
    static func main() throws {
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let storage = ClipStore(directory: temp)
        try storage.prepare()
        defer { try? FileManager.default.removeItem(at: temp) }
        for height in [720, 1080] {
            let width = height * 16 / 9
            let recorder = Recorder(storage: storage)
            var source: CVPixelBuffer?
            precondition(CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA, nil, &source) == kCVReturnSuccess)
            let image = source!
            let context = CIContext()
            let bounds = CGRect(x: 0, y: 0, width: width, height: height)
            context.render(CIImage(color: CIColor(red: 0.5, green: 0.5, blue: 0.5)).cropped(to: bounds), to: image)
            let detector = Detector()
            for n in 0..<5 {
                let paused = detector.process(image, mount: Mount(), now: Double(n)/10)
                precondition(paused?.condition.blocksVision == true && detector.boxes.isEmpty)
            }
            precondition(detector.predictionCount == 0)
            let pattern = CIFilter(name: "CICheckerboardGenerator", parameters: [
                "inputWidth": 13.0,
                "inputColor0": CIColor(red: 0.25, green: 0.25, blue: 0.25),
                "inputColor1": CIColor(red: 0.75, green: 0.75, blue: 0.75)
            ])!.outputImage!.cropped(to: bounds)
            for n in 5...11 {
                let frame = detector.process(pattern, mount: Mount(detectUsers: true), now: Double(n)/10)
                let expected: ViewCondition = n < 10 ? .recovering : .normal
                precondition(frame?.condition == expected, "tick \(n): \(String(describing: frame?.condition))")
                if n >= 10 { precondition(frame?.hasModel == true) }
                precondition(detector.predictionCount == max(0, n - 9))
            }
            precondition(detector.predictionCount == 2)
            print("PASS blocked frames skip prediction and clear frames resume")
            var format: CMVideoFormatDescription?
            precondition(CMVideoFormatDescriptionCreateForImageBuffer(allocator: nil, imageBuffer: image, formatDescriptionOut: &format) == noErr)
            recorder.onChange = { _, _, error in if let error { fatalError(error) } }
            recorder.onSaved = { error in if let error { fatalError(error) } }
            recorder.start(quotaGB: 1)
            for tick in 0..<14 {
                var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 10),
                                                presentationTimeStamp: CMTime(value: Int64(tick), timescale: 10),
                                                decodeTimeStamp: .invalid)
                var sample: CMSampleBuffer?
                precondition(CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: image, formatDescription: format!,
                                                                      sampleTiming: &timing, sampleBufferOut: &sample) == noErr)
                recorder.write(sample!)
                Thread.sleep(forTimeInterval: 0.1)
            }
            recorder.stop()
            precondition(recorder.pending.wait(timeout: .now() + 15) == .success)
            let clip = try storage.list().first!
            let video = AVAssetImageGenerator(asset: AVURLAsset(url: clip.url))
            video.requestedTimeToleranceAfter = .zero
            video.requestedTimeToleranceBefore = .zero
            func digits(_ tick: Int64) throws -> [Bool] {
                let frame = try video.copyCGImage(at: CMTime(value: tick, timescale: 10), actualTime: nil)
                precondition(frame.height == height && frame.width == width)
                let rect = CGRect(x: 0, y: 0, width: width / 3, height: height / 8)
                let rowBytes = Int(rect.width) * 4
                var bytes = [UInt8](repeating: 0, count: rowBytes * Int(rect.height))
                context.render(CIImage(cgImage: frame), toBitmap: &bytes, rowBytes: rowBytes, bounds: rect,
                               format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
                let mask = stride(from: 0, to: bytes.count, by: 4).map { bytes[$0] > 215 }
                precondition(mask.filter { $0 }.count > 350)
                precondition(bytes.min()! < 90)
                return mask
            }
            let a = try digits(0), b = try digits(11)
            precondition(zip(a, b).filter { $0 != $1 }.count > 12)
            print("PASS \(height)p H.264 decoded lower-left time overlay and second change")
            let finished = DispatchSemaphore(value: 0)
            Task.detached {
                let session = VideoReview()
                let duration = try await session.open(clip.url, from: 0)
                precondition(duration > 1)
                var last = -1.0
                var frames = 0
                while let frame = try await session.next(mount: Mount(), stationary: false) {
                    precondition(frame.time > last && frame.road.hasModel && frame.image.width == 1280)
                    precondition(!frame.measured && frame.approach == nil)
                    precondition(!frame.street.unavailable && frame.street.limit == nil && frame.entries.isEmpty)
                    precondition(frame.road.condition == .covered && frame.road.space == nil && frame.cars.isEmpty)
                    if frames == 0 {
                        var vision = StreetVision()
                        let reading = vision.scan(frame.image, time: frame.time)
                        precondition(!reading.unavailable && reading.limit == nil)
                    }
                    last = frame.time
                    frames += 1
                }
                precondition(frames >= 10)
                _ = try await session.open(clip.url, from: 0.5)
                let seek = try await session.next(mount: Mount(calibrated: true), stationary: false)
                precondition(seek?.measured == true && (seek?.time ?? 0) >= 0.49)
                print("PASS \(height)p offline Core ML review, \(frames) decoded frames and seek")
                var loop = ReviewLoop()
                loop.setStart(0.5)
                precondition(loop.setEnd(0.8))
                var previous = [Double]()
                for _ in 0..<2 {
                    _ = try await session.open(clip.url, from: loop.first!)
                    var times = [Double]()
                    while let sample = try await session.next(mount: Mount(), stationary: false) {
                        times.append(sample.time)
                        if loop.atEnd(sample.time) { break }
                    }
                    precondition(times.count >= 2 && times[0] >= 0.49 && loop.atEnd(times.last!))
                    precondition(previous.isEmpty || previous == times)
                    previous = times
                }
                print("PASS \(height)p repeated A-B review produced identical video timestamps")
                finished.signal()
            }
            precondition(finished.wait(timeout: .now() + 90) == .success)
            try FileManager.default.removeItem(at: clip.url)

            // Simulate both sides of the minute boundary using the actual writer.
            var clock = 0.0
            let writer = Recorder(storage: storage, uptime: { clock })
            var ids = Set<UUID>()
            writer.onSegment = { id, _ in ids.insert(id) }
            writer.onSaved = recorder.onSaved
            writer.onChange = recorder.onChange
            writer.start(quotaGB: 1)
            for tick in [0,1,2,3,599,600,601,602,603,604] {
                clock = Double(tick)/10
                var info = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: 10),
                    presentationTimeStamp: CMTime(value: Int64(tick), timescale: 10), decodeTimeStamp: .invalid)
                var next: CMSampleBuffer?
                precondition(CMSampleBufferCreateReadyWithImageBuffer(allocator: nil, imageBuffer: image,
                    formatDescription: format!, sampleTiming: &info, sampleBufferOut: &next) == noErr)
                writer.write(next!)
                if tick == (height == 720 ? 599 : 603) { writer.protectIncident() }
                Thread.sleep(forTimeInterval: 0.1)
            }
            writer.stop()
            precondition(writer.pending.wait(timeout: .now() + 30) == .success)
            let segments = try storage.list()
            precondition(segments.count == 2 && ids.count == 2)
            for part in segments {
                precondition(part.pinned)
                let root = part.url.deletingPathExtension().lastPathComponent.dropFirst(5)
                precondition(ids.contains(UUID(uuidString: String(root))!))
                try FileManager.default.removeItem(at: part.url)
            }
            print("PASS \(height)p event protection across rollover with stable clip IDs")
        }
    }
}
