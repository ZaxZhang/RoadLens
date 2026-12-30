import Foundation
import ImageIO
import CoreGraphics

// Each RoadLens preview shows bright labels and blue accents in the centre
// of the screen. Ignore the very edges, where launch animations expose wallpaper.
guard CommandLine.arguments.count == 2,
      let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, nil),
      let frame = CGImageSourceCreateImageAtIndex(source, 0, nil) else { exit(2) }
let width = 320, height = 320
let bitmap = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 4 * width,
                       space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
bitmap.draw(frame, in: CGRect(x: 0, y: 0, width: width, height: height))
let pixels = bitmap.data!.assumingMemoryBound(to: UInt8.self)
// During rotation a clipped portrait frame can still contain valid labels
// and icons. Ignore these frames until the black unused region is gone.
// The dark review layout intentionally has a black controls panel.
// Check the synthetic road and the turquoise transport control separately.
var sky = 0, transport = 0
var bright = 0, accent = 0, black = 0
for row in 16..<304 {
    for column in 16..<304 {
        let index = (row * width + column) * 4
        let r = pixels[index], g = pixels[index + 1], b = pixels[index + 2]
        let x = frame.width > frame.height ? column : row
        let y = frame.width > frame.height ? row : 319-column
        if x > 195 && x < 252 && y > 55 && y < 162 && r < 132 && g > 190 && b > 180 && abs(Int(g)-Int(b)) < 45 {
            transport += 1
        }
        if x > 18 && x < 175 && y > 38 && y < 186 && r > 130 && g > 166 && b > 210 && Int(b)-Int(r) > 15 {
            sky += 1
        }
        if max(r, g, b) < 4 { black += 1 }
        if min(r, g, b) > 172 { bright += 1 }
        if Int(b) > Int(r) + 45 && b > 145 && g > 70 { accent += 1 }
    }
}
print("Preview pixels: \(bright) bright, \(accent) blue, \(black) black")
if CommandLine.arguments[1].hasSuffix("-recognitionWide.png") {
    print("Review scene: \(sky) sky pixels, \(transport) transport pixels")
    exit(sky > 1500 && transport > 80 && bright > 800 ? 0 : 1)
}
guard bright > 80, accent > 70, black < 288 * 288 / 4 else { exit(1) }
