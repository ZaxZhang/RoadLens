// Run with the macOS Swift toolchain. Exercises Apple's compiler and prediction API.
import CoreML
import CoreVideo
import Foundation

for name in ["RoadObjects", "RoadReview"] {
    let source = URL(fileURLWithPath: "RoadLens/Resources/\(name).mlmodel")
    let compiled = try MLModel.compileModel(at: source)
    defer { try? FileManager.default.removeItem(at: compiled) }
    let config = MLModelConfiguration()
    config.computeUnits = .cpuOnly
    let model = try MLModel(contentsOf: compiled, configuration: config)
    var storage: CVPixelBuffer?
    let status = CVPixelBufferCreate(nil, 640, 352, kCVPixelFormatType_32BGRA, nil, &storage)
    guard status == kCVReturnSuccess, let image = storage else { fatalError("No pixel buffer") }
    CVPixelBufferLockBaseAddress(image, [])
    memset(CVPixelBufferGetBaseAddress(image)!, 0, CVPixelBufferGetDataSize(image))
    CVPixelBufferUnlockBaseAddress(image, [])
    let input = try MLDictionaryFeatureProvider(dictionary: ["image": MLFeatureValue(pixelBuffer: image)])
    let prediction = try model.prediction(from: input)
    guard let array = prediction.featureValue(for: "predictions")?.multiArrayValue,
          array.count == 4620 * 11, array.dataType == .float32,
          array.shape.last?.intValue == 11, array.shape.dropLast().last?.intValue == 4620 else {
        fatalError("Unexpected \(name) output format")
    }
    print("Core ML output", name, array.shape)
}
