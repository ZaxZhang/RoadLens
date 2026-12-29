// swiftc -O RoadLens/Core/*.swift Scripts/DecoderBench.swift -o /tmp/bench && /tmp/bench
import Foundation
@main enum DecoderBench {
    static func main() {
        var input = [Float](repeating: 0.002, count: Decoder.rows * 8)
        for i in stride(from: 17, to: Decoder.rows, by: 193) {
            input[8*i+4+i%4] = 0.88
        }
        input.withUnsafeBufferPointer { buffer in
            let ptr = buffer.baseAddress!
            var checksum = 0
            func run(_ fast: Bool) -> Double {
                let start = DispatchTime.now().uptimeNanoseconds
                for _ in 0..<1000 {
                    let boxes = fast ? Decoder.decode(ptr, rowStep: 8, colStep: 1)
                        : Decoder.decode { Double(ptr[$0*8 + $1]) }
                    checksum += boxes.count
                }
                return Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6
            }
            var a = [Double](), b = [Double]()
            for i in 0..<11 {
                if i % 2 == 0 { a.append(run(false)); b.append(run(true)) }
                else { b.append(run(true)); a.append(run(false)) }
            }
            print("Median us/frame, scalar",a.sorted()[5],"optimized",b.sorted()[5],"checksum",checksum)
        }
    }
}
