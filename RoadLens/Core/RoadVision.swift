import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

// Borrowed BGRA bytes. Callers keep the pixel buffer locked for the whole analysis.
struct Pixels {
    let data: UnsafePointer<UInt8>
    let stride: Int
    let width: Int
    let height: Int

    @inline(__always) func rgb(_ x: Int, _ y: Int) -> (Int, Int, Int) {
        let p = data + y * stride + x * 4
        return (Int(p[2]), Int(p[1]), Int(p[0]))
    }
    @inline(__always) func light(_ x: Int, _ y: Int) -> Int {
        let (r, g, b) = rgb(x, y)
        return (r + 2 * g + b) >> 2
    }

    // Shared 7-tap network at each candidate pixel. Center subtraction
    // removes exposure bias. Only the weaker replay ridges need inference.
    func paintPixel(_ x: Int, _ y: Int, radius: Int) -> Bool {
        typealias W = PaintWeights
        let center = light(x,y)
        var a = SIMD8<Float>.zero
        for j in 0..<8 { a[j] = W.bias0[j] }
        for k in 0..<7 {
            let f = max(-2, min(2, Float(light(x + (k-3)*radius/3,y)-center)/32))
            for j in 0..<8 { a[j] += f * W.weight0[j*7+k] }
        }
        var score = W.bias4[0]
        for j in 0..<4 {
            var b = W.bias2[j]
            for k in 0..<8 { b += max(0,a[k])*W.weight2[j*8+k] }
            score += max(0,b)*W.weight4[j]
        }
        return score > 3
    }

    func color(in box: CGRect) -> Lamp? {
        let x0 = max(0, Int(box.minX * Double(width)))
        let x1 = min(width, Int(box.maxX * Double(width)))
        let y0 = max(0, Int(box.minY * Double(height)))
        let y1 = min(height, Int(box.maxY * Double(height)))
        guard x1 > x0 + 4, y1 > y0 + 6 else { return nil }
        var votes = [0, 0, 0]
        for y in y0..<y1 {
            for x in x0..<x1 {
                let (r, g, b) = rgb(x, y)
                if r > 154 && r > g * 3 / 2 && r > b + 55 { votes[0] += 1 }
                else if r > 165 && g > 108 && g > b + 55 && r > g { votes[1] += 1 }
                else if g > 135 && g > r + 54 && g > b - 22 { votes[2] += 1 }
            }
        }
        let count = votes.max() ?? 0
        guard count >= max(5, (x1 - x0) * (y1 - y0) / 60),
              count * 3 > votes.reduce(0, +) * 2, let i = votes.firstIndex(of: count) else { return nil }
        return Lamp.allCases[i]
    }

    // Find bright paint ridges with dark asphalt on both sides. A bounded consensus fit
    // rejects isolated reflections, vehicle edges and lines outside the driving corridor.
    func boundaries(horizon: Double, ignoring cars: [CGRect]) -> Lanes? {
        let (left, right) = candidates(horizon: horizon, ignoring: cars, bottom: 0.94, compact: false)
        guard let l = left, let r = right else { return nil }
        return pair(l, r, horizon)
    }

    func candidates(horizon: Double, ignoring cars: [CGRect], bottom: Double, compact: Bool) -> (Boundary?, Boundary?) {
        var left = [[Double]](), right = [[Double]](), ys = [Double]()
        let start = compact ? max(0.40, horizon + 0.04) : max(horizon + 0.065, 0.52)
        guard bottom - start > 0.11 else { return (nil, nil) }
        for i in 0..<31 {
            let y = start + (bottom - start) * Double(i) / 30
            let py = Int(y * Double(height))
            let delta = y - horizon
            let radius = max(4, Int(delta * Double(width) * (compact ? 0.085 : 0.058)))
            let spread = min(0.49, delta * 1.62 + 0.075)
            let xMax = min(width - radius - 1, Int((0.5 + spread) * Double(width)))
            var px = max(radius, Int((0.5 - spread) * Double(width)))
            var a = [Double](), b = [Double]()
            while px < xMax {
                defer { px += 2 }
                let (r, g, blue) = rgb(px, py)
                let v = (r + 2 * g + blue) >> 2
                let contrast = compact ? max(21, min(37, v / 4)) : 37
                let lower = min(v - light(px - radius, py), v - light(px + radius, py))
                let standard = v > (compact ? 64 : 100) && min(r,g) > (compact ? 57 : 88) &&
                    (blue > (compact ? 50 : 70) || r > blue + 35) && lower > contrast
                guard standard || (compact && lower >= 12 && min(r,g) >= 35 &&
                    abs(r-g) < 38 && paintPixel(px, py, radius: radius)) else { continue }
                let x = Double(px) / Double(width)
                guard !cars.contains(where: { $0.contains(CGPoint(x: x, y: y)) }) else { continue }
                if x < 0.5, a.count < 9 { a.append(x) }
                if x >= 0.5, b.count < 9 { b.append(x) }
                px += radius / 2
            }
            left.append(a); right.append(b); ys.append(y)
        }
        let span = compact ? max(0.10, min(0.15, (bottom - start) * 0.47)) : 0.15
        return (fit(left, ys, -1, horizon, span), fit(right, ys, 1, horizon, span))
    }

    func pair(_ l: Boundary, _ r: Boundary, _ horizon: Double) -> Lanes? {
        let pair = Lanes(left: l, right: r)
        guard (0.39...1.29).contains(pair.width(1)),
              abs(pair.vanishingY - horizon) < 0.075,
              abs(pair.left.x(pair.vanishingY) - 0.5) < 0.09 else { return nil }
        return pair
    }

    private func fit(_ rows: [[Double]], _ ys: [Double], _ sign: Double, _ horizon: Double, _ span: Double) -> Boundary? {
        var winner = [CGPoint](), high = 0.0
        for first in strideFrom(0, to: rows.count - 9, by: 2) {
            for last in strideFrom(first + 9, to: rows.count, by: 3) {
                for p in rows[first] {
                    for q in rows[last] {
                        let slope = (q - p) / (ys[last] - ys[first])
                        let line = Boundary(slope: slope, intercept: p - slope * ys[first])
                        guard (0.13...1.68).contains(slope * sign),
                              abs(line.x(horizon) - 0.5) < 0.092 else { continue }
                        var inliers = [CGPoint]()
                        for (i, y) in ys.enumerated() {
                            let pred = line.x(y)
                            let tolerance = 0.006 + (y - horizon) * 0.022
                            if let x = rows[i].first(where: { abs($0 - pred) < tolerance }) {
                                inliers.append(CGPoint(x: x, y: y))
                            }
                        }
                        guard inliers.count >= 10, let a = inliers.first, let b = inliers.last, b.y - a.y > span else { continue }
                        let score = Double(inliers.count) - 36 * abs(line.x(horizon) - 0.5) - abs(slope)
                        if score > high { winner = inliers; high = score }
                    }
                }
            }
        }
        guard !winner.isEmpty else { return nil }
        let n = Double(winner.count)
        let mx = winner.reduce(0) { $0 + $1.x } / n, my = winner.reduce(0) { $0 + $1.y } / n
        let variance = winner.reduce(0.0) { $0 + ($1.y - my) * ($1.y - my) }
        guard variance > 0 else { return nil }
        let covariance = winner.reduce(0.0) { $0 + ($1.y - my) * ($1.x - mx) }
        let slope = covariance / variance
        return Boundary(slope: slope, intercept: mx - slope * my)
    }

    private func strideFrom(_ start: Int, to end: Int, by step: Int) -> StrideTo<Int> {
        Swift.stride(from: start, to: end, by: step)
    }

    // Sample the lane in road-plane coordinates, excluding the lane edges and cars.
    func arrow(in lines: Lanes, cars: [CGRect]) -> Arrow? {
        let w = 48, h = 144
        var mask = [Bool](repeating: false, count: w * h)
        for j in 0..<h {
            let y = lines.vanishingY + 1.6 / (15.0 - Double(j) * 0.08)
            guard y < 0.955 else { continue }
            let py = Int(y * Double(height))
            var values = [Int]()
            for i in 0..<w {
                let x = lines.left.x(y) + (0.1 + 0.8 * Double(i) / Double(w)) * lines.width(y)
                guard (0..<1).contains(x), !cars.contains(where: { $0.contains(CGPoint(x: x, y: y)) }) else {
                    values.append(0); continue
                }
                let (r, g, b) = rgb(Int(x * Double(width)), py)
                values.append(min(r, g, b))
            }
            let threshold = max(122, values.sorted()[w / 2] + 47)
            for i in 0..<w { mask[j * w + i] = values[i] > threshold }
        }
        return Paint.classify(mask, width: w)
    }
}

enum Paint {
    // Reject clipped, very wide or compound marks. A turn arrow has a long vertical
    // stem and a wide upper section projecting to one side of it.
    static func classify(_ input: [Bool], width w: Int) -> Arrow? {
        var mask = input
        let h = mask.count / w
        var result: Arrow?
        for start in mask.indices where mask[start] {
            var group = [start], k = 0
            mask[start] = false
            while k < group.count {
                let p = group[k]
                k += 1
                for q in [p-1, p+1, p-w, p+w] where q >= 0 && q < mask.count && mask[q] && abs(q % w - p % w) < 2 {
                    group.append(q); mask[q] = false
                }
            }
            guard group.count >= 68 else { continue }
            let xs = group.map { $0 % w }, ys = group.map { $0 / w }
            guard let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max(),
                  x0 > 0, x1 < w - 1, y0 > 0, y1 < h - 1,
                  (10...36).contains(x1 - x0), (28...105).contains(y1 - y0) else { continue }
            let length = y1 - y0
            let stem = group.filter { $0 / w > y0 + length * 6 / 10 }.map { $0 % w }
            let head = group.filter { $0 / w < y0 + length * 5 / 10 }.map { $0 % w }
            guard let a = stem.min(), let b = stem.max(), b - a < 9, stem.count >= length / 2,
                  let l = head.min(), let r = head.max(), r - l >= 10,
                  (r - l) > (b - a) * 2 else { continue }
            let center = (a + b) / 2
            let direction: Arrow
            if center - l >= 9 && r - center <= 4 { direction = .left }
            else if r - center >= 9 && center - l <= 4 { direction = .right }
            else if abs(l + r - 2 * center) <= 5 { direction = .straight }
            else { continue }
            if result != nil { return nil }
            result = direction
        }
        return result
    }
}

private struct Stable<T: Equatable> {
    private var last: T?
    private var count = 0
    mutating func update(_ sample: T?, frames: Int = 3) -> T? {
        count = last == sample ? min(10, count + 1) : 1
        last = sample
        return count >= frames ? sample : nil
    }
}

struct RoadTracker {
    private var previousLights: CGRect?
    private var stripeSearch = StripeSearch()
    private var liveHood = HoodEvidence()
    private var paintHistory = ReplayPaintHistory()
    private var replayHorizon = ReviewHorizon()
    private var calibration = LaneCalibration()
    private var motion = VisualMotion()
    private var lastTime = -Double.infinity
    private var oldMount: Mount?
    private var lead = LeadWindow()
    private var color = Stable<Lamp>()
    private var arrow = Stable<Arrow>()
    private var edge = Stable<RoadAlert>()

    mutating func analyze(_ pixels: Pixels, objects: [Detection]?, mount: Mount, now: Double) -> RoadState {
        if now <= lastTime || now - lastTime > 0.85 || mount != oldMount { self = RoadTracker() }
        if now - lastTime > 0.2 { previousLights = nil }
        lastTime = now; oldMount = mount
        var result = RoadState()
        result.hasModel = objects != nil
        let lights = (objects ?? []).filter { $0.kind == .signal && $0.rect.midY < 0.58 && abs($0.rect.midX - 0.5) < 0.33 }
        let colors = lights.compactMap { pixels.color(in: $0.rect) }
        result.lamp = color.update(colors.count == lights.count && colors.allSatisfy({ $0 == colors.first }) ? colors.first : nil)
        var liveCutoff: Double?
        let hoodEdge: Double?
        if mount.reviewBottom == nil, mount.calibrated, objects != nil {
            hoodEdge = liveHood.observe(pixels, at: now)
        } else {
            liveHood = HoodEvidence()
            hoodEdge = nil
        }
        let boxes = (objects ?? []).compactMap { detection -> CGRect? in
            if detection.kind == .signal { return nil }
            if HoodEvidence.rejectsLive(detection, edge: hoodEdge) {
                liveCutoff = hoodEdge
                return nil
            }
            return detection.rect
        }
        let hood = boxes.filter(mount.probableHood).map(\.minY).min()
        let limit = min(mount.reviewBottom ?? 1, hood ?? 1, liveCutoff ?? 1)
        let cars = boxes.filter { !mount.probableHood($0) && $0.midY < limit }
        // Keep the hood masked without hiding road paint above the seam.
        let roadMasks = liveCutoff == nil ? cars : cars + [CGRect(x: 0, y: limit, width: 1, height: 1-limit)]
        result.boxes = cars
        result.visibleBottom = min(0.94, limit)
        if mount.reviewBottom != nil && mount.showLightRows {
            result.lightRow = pixels.lightRow(bottom: result.visibleBottom, prior: previousLights)
            previousLights = result.lightRow
        }
        var lanes: Lanes?
        let seeds = [mount.horizon] + (mount.calibrated ? [] : [0.46, 0.36, 0.56].filter { abs($0 - mount.horizon) > 0.025 })
        var alternatives = [Lanes]()
        var singles = [Boundary]()
        let scan = mount.reviewBottom != nil && !mount.calibrated
        for seed in (scan ? seeds + [0.54] : seeds) {
            if mount.reviewBottom != nil {
                let (l, r) = pixels.candidates(horizon: seed, ignoring: cars, bottom: result.visibleBottom, compact: true)
                if let l, let r, let pair = pixels.pair(l, r, seed) {
                    alternatives.append(pair)
                    if lanes == nil { lanes = pair }
                }
                if scan { singles += [l, r].compactMap { $0 } }
                if result.markings.isEmpty, (l == nil) != (r == nil) {
                    result.markings = [l, r].compactMap { $0 }
                }
            } else {
                lanes = pixels.boundaries(horizon: seed, ignoring: roadMasks)
            }
            if lanes != nil && !scan { break }
        }
        if scan, let hint = replayHorizon.observe(alternatives, time: now) {
            result.horizonHint = hint
        }
        if scan {
            if let hint = result.horizonHint {
                alternatives.sort { abs($0.vanishingY - hint) < abs($1.vanishingY - hint) }
            }
            let bottom = result.visibleBottom
            let selected = paintHistory.select(alternatives, singles: singles, now: now) { prior in
                return [prior.vanishingY, prior.vanishingY - 0.04].flatMap { seed -> [Boundary] in
                    let (l, r) = pixels.candidates(horizon: seed, ignoring: cars,
                                                   bottom: min(bottom, 0.76), compact: true)
                    return [l, r].compactMap { $0 }
                }
            }
            result.markings = selected
            lanes = selected.count == 2 ? Lanes(left: selected[0], right: selected[1]) : nil
        }
        if let lanes {
            result.markings = [lanes.left, lanes.right]
        }
        result.lanes = lanes
        result.fragments = stripeSearch.observe(pixels, state: result, mount: mount, time: now)
        if !mount.calibrated {
            result.suggestion = calibration.observe(lanes, mount: mount, at: now)
            return result
        }
        if mount.reviewBottom != nil, let lines = lanes, !mount.matchesRoad(lines) {
            result.poseMismatch = true
            motion = VisualMotion()
            lead = LeadWindow()
            return result
        }
        if mount.measureMotion {
            result.visualSpeed = motion.measure(pixels, lanes: objects == nil ? nil : lanes, mount: mount, cars: cars + (limit < 1 ? [CGRect(x: 0, y: limit, width: 1, height: 1-limit)] : []), at: now)
        }
        var danger: RoadAlert?, paint: Arrow?, target: CGRect?, gap: Double?
        if let lanes, mount.calibrated {
            let offset = mount.vehicleOffset(lanes)
            if abs(offset) >= 0.22 { danger = offset < 0 ? .left : .right }
            paint = pixels.arrow(in: lanes, cars: roadMasks)
            for car in cars where car.maxY < limit {
                if let d = mount.range(to: car, lanes: lanes), d < (gap ?? .infinity) {
                    target = car; gap = d
                }
            }
        }
        result.edge = edge.update(danger)
        result.arrow = arrow.update(paint, frames: 2)
        result.distance = lead.observe(boxes: cars, target: target, gap: gap, time: now)
        result.leadSamples = lead.count
        if result.distance != nil, let target {
            result.vehicle = target
            if mount.reviewBottom != nil { result.rangeSensitivity = mount.rangeSensitivity(bottom: target.maxY) }
        }
        return result
    }
}

enum PaintStyle: String { case solid = "实", broken = "虚", uncertain = "待定" }

/// Display-only. Locations are normalized pixels before projection, metres afterwards.
struct PaintTrace {
    let index: Int // -1, 0, 1, 2 from left to right
    var style: PaintStyle
    let points: [CGPoint]
    let bend: Double
    var outer: Bool { index == -1 || index == 2 }
}

extension Pixels {
    func paintTrace(_ index: Int, lanes: Lanes, masks: [CGRect], reviewBottom: Double? = nil) -> PaintTrace? {
        fitPaint(index, horizon: lanes.vanishingY, masks: masks, reviewBottom: reviewBottom) { v in
            lanes.left.x(v) + Double(index)*lanes.width(v)
        }
    }

    // Only the opt-in paint display uses this second pass. Neither the fitted
    // points nor their curvature enter ranging, speed or lane departure logic.
    func liveTraces(lanes: Lanes, masks: [CGRect], bottom: Double) -> [PaintTrace] {
        var traces = (-1...2).compactMap { paintTrace($0, lanes: lanes, masks: masks) }
        for side in 0...1 where !traces.contains(where: { $0.index == side }) {
            guard let line = paintTrace(side, lanes: lanes, masks: masks, reviewBottom: bottom),
                  let first = line.points.first, let last = line.points.last,
                  last.y-first.y >= 0.13, abs(line.bend) <= 0.09 else { continue }
            let seed = side == 0 ? lanes.left : lanes.right
            guard line.points.allSatisfy({ abs($0.x-seed.x($0.y)) < 0.055 }) else { continue }
            traces.append(line)
        }
        return traces
    }

    func reviewTraces(_ road: RoadState, masks: [CGRect]) -> [PaintTrace] {
        if let lanes = road.lanes {
            return [0,1].compactMap {
                paintTrace($0, lanes: lanes, masks: masks, reviewBottom: road.visibleBottom)
            }
        }
        // A lone boundary supplies only a search corridor for its own side.
        // No second line or ranging geometry is inferred.
        guard road.markings.count == 1, let line = road.markings.first,
              abs(line.slope) >= 0.13 else { return [] }
        let horizon = (0.5-line.intercept)/line.slope
        guard (0.28...0.60).contains(horizon),
              let trace = fitPaint(line.slope < 0 ? 0 : 1, horizon: horizon,
                                   masks: masks, reviewBottom: road.visibleBottom, base: line.x) else { return [] }
        return [trace]
    }

    private func fitPaint(_ index: Int, horizon: Double, masks: [CGRect],
                          reviewBottom: Double?, base: (Double) -> Double) -> PaintTrace? {
        let review = reviewBottom != nil
        let start = max(review ? 0.36 : 0.54, horizon + (review ? 0.035 : 0.07))
        let end = reviewBottom.map { min($0, horizon + 0.34) } ?? 0.94
        guard end-start >= 0.12 else { return nil }
        guard start < 0.72, width >= 320, height >= 180 else { return nil }
        let outer = index < 0 || index > 1
        var samples = [(row: Int, dx: Double)]()
        var paired = [(row: Int, dx: Double)]()
        var occluded = Set<Int>()
        // Use denser row sampling in replay so short dashes do not fall
        // between sample rows. Keep live sampling and geometry unchanged.
        let steps = review ? min(112, Int((end-start)*Double(height))) : 64
        let minSpan = review ? (steps*28+63)/64 : 28
        let maxGap = steps*15/64
        func y(_ i: Int) -> Double { start + (end-start)*Double(i)/Double(steps) }

        for i in 0...steps {
            let v = y(i), predicted = base(v)
            let py = Int(v * Double(height))
            let radius = max(5, Int((v - horizon) * Double(width) * 0.06))
            let center = Int(predicted * Double(width))
            let window = Int(Double(width) * (outer ? 0.024 : 0.03))
            guard center >= window + radius, center + window + radius < width else { continue }
            let area = CGRect(x: predicted-0.03, y: v-0.003, width: 0.06, height: 0.006)
            if masks.contains(where: { $0.intersects(area) }) { occluded.insert(i); continue }
            if review {
                // Paired white dashes often merge inside the ordinary contrast window.
                // Follow the inner stripe only where both bright runs are visible.
                let reach = Int(0.09 * Double(width))
                let lo = max(1,center-reach), hi = min(width-2,center+reach)
                var runs = [(center: Double, size: Int)]()
                var px = lo
                while px < hi {
                    if light(px,py) < 165 { px += 1; continue }
                    let first = px
                    while px < hi && light(px,py) >= 165 { px += 1 }
                    let size = px-first
                    if size >= 3 && size <= 28 && first > lo && px < hi &&
                        light(first-2,py) < 150 && light(px+1,py) < 150 {
                        runs.append((Double(first+px-1)/2,size))
                    }
                }
                if let pair = zip(runs,runs.dropFirst()).first(where: { a,b in
                    let spacing = b.center-a.center
                    let ratio = spacing / Double(a.size+b.size)
                    return spacing >= 7 && spacing <= 50 && (0.68...1.65).contains(ratio) &&
                        max(a.size,b.size) <= 2*min(a.size,b.size) &&
                        abs((a.center+b.center)/2-Double(center)) < 34
                }) {
                    let x = (index == 0 ? pair.1.center : pair.0.center)/Double(width)
                    if !masks.contains(where: { $0.contains(CGPoint(x:x,y:v)) }) {
                        paired.append((i,x-predicted))
                    }
                }
            }
            var hits = 0, sum = 0
            for px in (center-window)...(center+window) {
                let value = light(px, py)
                guard value > 110, value - light(px-radius,py) > 37,
                      value - light(px+radius,py) > 37 else { continue }
                hits += 1; sum += px
            }
            if hits >= 2 && hits <= 2*radius {
                samples.append((i, Double(sum)/Double(hits*width) - predicted))
            }
        }
        if paired.count >= 12, let first = paired.first?.row, let last = paired.last?.row, last-first >= minSpan {
            // Fit only across observed paint. Three separated samples propose
            // a quadratic residual; require supporting points in each third.
            let span = Double(last-first)
            func normalized(_ i: Int) -> Double { Double(i-first)/span }
            var best = 0.0
            var support = [(row: Int, dx: Double)]()
            let seeds = paired.enumerated().compactMap { $0.offset % max(1,paired.count/12) == 0 ? $0.element : nil }
            for a in seeds where normalized(a.row) < 0.25 {
                for b in seeds where (0.36...0.64).contains(normalized(b.row)) {
                    for c in seeds where normalized(c.row) > 0.75 {
                        let ta = normalized(a.row), tb = normalized(b.row), tc = normalized(c.row)
                        let slope = (b.dx-a.dx)/(tb-ta)
                        let bend = ((c.dx-b.dx)/(tc-tb)-slope)/(tc-ta)
                        guard abs(bend) < 0.09 else { continue }
                        func fit(_ i: Int) -> Double {
                            let t = normalized(i)
                            return a.dx + (t-ta)*(slope+bend*(t-tb))
                        }
                        let valid = paired.filter { abs($0.dx-fit($0.row)) < 0.009 }
                        let score = valid.reduce(0.0) { total, hit in
                            let error = (hit.dx-fit(hit.row))/0.009
                            return total + 1 - error*error
                        }
                        guard score > best, valid.count >= max(11,paired.count*2/3),
                              let lo = valid.first?.row, let hi = valid.last?.row, hi-lo >= minSpan,
                              !zip(valid,valid.dropFirst()).contains(where: { $1.row-$0.row > maxGap }) else { continue }
                        best = score
                        support = valid
                    }
                }
            }
            if let lo = support.first?.row, let hi = support.last?.row {
                // Refit to all inliers, not just the three seed pixels. Centering
                // the coordinates keeps the quadratic solve well conditioned.
                let n = Double(support.count)
                let meanT = support.reduce(0.0) { $0 + normalized($1.row) } / n
                let meanX = support.reduce(0.0) { $0 + $1.dx } / n
                var tt = 0.0, tu = 0.0, uu = 0.0, tx = 0.0, ux = 0.0
                for sample in support {
                    let t = normalized(sample.row)-meanT, u = t*t, x = sample.dx-meanX
                    tt += u
                    tu += t*u
                    uu += u*u
                    tx += t*x
                    ux += u*x
                }
                uu -= tt*tt/n
                let determinant = tt*uu-tu*tu
                guard determinant > 1e-8 else { return nil }
                let bend = (tt*ux-tu*tx)/determinant
                guard abs(bend) < 0.09 else { return nil }
                let slope = (tx-tu*bend)/tt
                let points = (lo...hi).map { i -> CGPoint in
                    let t = normalized(i)-meanT
                    let offset = meanX + slope*t + bend*(t*t-tt/n)
                    return CGPoint(x: base(y(i))+offset, y: y(i))
                }
                return PaintTrace(index:index,style:.uncertain,points:points,bend:bend)
            }
        }
        guard let first = samples.first?.row, let last = samples.last?.row,
              last-first >= (outer ? 14 : (review ? minSpan : 42)), samples.count >= (outer ? 12 : (review ? 12 : 28)) else { return nil }
        // Fit residuals to three well-separated groups, rejecting unsupported bends.
        let span = Double(last-first)
        func t(_ i: Int) -> Double { Double(i-first)/span }
        var anchors = [(Double, Double)]()
        for target in [0.1, 0.5, 0.9] {
            let group = samples.filter { abs(t($0.row)-target) <= 0.14 }
            guard group.count >= (review ? 2 : 3) else { return nil }
            anchors.append((group.reduce(0.0) { $0+t($1.row) }/Double(group.count),
                            group.reduce(0.0) { $0+$1.dx }/Double(group.count)))
        }
        let (a,u) = anchors[0], (b,v) = anchors[1], (c,w) = anchors[2]
        let slope = (v-u)/(b-a)
        let q = ((w-v)/(c-b)-slope)/(c-a)
        func residual(_ i: Int) -> Double { u + (t(i)-a)*(slope + q*(t(i)-b)) }
        guard abs(q) < 0.18, samples.allSatisfy({ abs($0.dx-residual($0.row)) < (review ? 0.014 : 0.009) }) else { return nil }
        guard !zip(samples, samples.dropFirst()).contains(where: { $0.1.row - $0.0.row > maxGap }) else { return nil }
        let gaps = zip(samples, samples.dropFirst()).filter { pair in
            let lo = pair.0.row, hi = pair.1.row
            return hi-lo >= max(4,steps/16) && hi-lo <= maxGap && !(lo...hi).contains(where: occluded.contains)
        }.count
        let style: PaintStyle = samples.count >= Int(span*0.90) && gaps == 0 ? .solid :
            (gaps >= 2 && occluded.isEmpty ? .broken : .uncertain)
        let points = (first...last).map { CGPoint(x: base(y($0))+residual($0), y: y($0)) }
        return PaintTrace(index: index, style: style, points: points, bend: q)
    }
}

extension PaintTrace {
    var ordered: Bool {
        points.count >= 2 && points.allSatisfy { $0.x.isFinite && $0.y.isFinite } &&
            zip(points,points.dropFirst()).allSatisfy { $0.y < $1.y }
    }

    // Image rows are visited in increasing order. Advance each cursor only once.
    func sampleX(at y: CGFloat, cursor: inout Int) -> CGFloat? {
        while cursor < points.count && points[cursor].y < y { cursor += 1 }
        guard cursor < points.count else { return nil }
        let b = points[cursor]
        if b.y == y { return b.x }
        guard cursor > 0 else { return nil }
        let a = points[cursor-1]
        guard a.y < y && b.y > a.y else { return nil }
        return a.x + (b.x-a.x)*(y-a.y)/(b.y-a.y)
    }

    func agrees(with old: PaintTrace) -> Bool {
        guard ordered, old.ordered else { return false }
        var start: CGFloat?, end: CGFloat?, cursor = 0
        for p in points {
            guard let x = old.sampleX(at:p.y,cursor:&cursor) else { continue }
            guard abs(p.x-x) < 0.022 else { return false }
            if start == nil { start = p.y }
            end = p.y
        }
        guard let start, let end else { return false }
        return end-start >= 0.11
    }
}

struct PaintMonitor {
    // Camera overlay only. Never project a single trace into the road model.
    private(set) var single: PaintTrace?
    private var prior = [Int: PaintTrace]()
    mutating func update(_ traces: [PaintTrace]) -> [PaintTrace] {
        single = nil
        defer { prior = Dictionary(uniqueKeysWithValues: traces.map { ($0.index,$0) }) }
        let stable = traces.filter { line in
            guard let old = prior[line.index], old.style == line.style,
                  let a = old.points.last, let b = line.points.last else { return false }
            return abs(old.bend-line.bend) < 0.05 && abs(a.x-b.x) < 0.045 && abs(a.y-b.y) < 0.04
        }
        let inner = stable.filter { !$0.outer }
        if inner.count == 1, let line = inner.first, let old = prior[line.index],
           let start = line.points.first, let end = line.points.last,
           end.y-start.y >= 0.13, abs(line.bend) <= 0.09,
           traces.filter({ !$0.outer }).allSatisfy({ abs($0.bend-line.bend) < 0.06 }) {
            // Compare the two fits over shared image rows, not only at their tips.
            if line.agrees(with: old) {
                single = line
            }
        }
        guard let l = stable.first(where: { $0.index == 0 }),
              let r = stable.first(where: { $0.index == 1 }),
              abs(l.bend-r.bend) < 0.06, PaintTrace.compatible(l,r) else { return [] }
        return stable
    }
}

extension Pixels {
    // Bright points along the side of a passing vehicle can remain visible
    // even when its outline is lost. They are also common on barriers.
    func lightRow(bottom: Double, prior: CGRect? = nil) -> CGRect? {
        guard width == 640, height == 352, bottom >= 0.60 else { return nil }
        var points = [CGPoint]()
        for y in 145..<min(256, Int(bottom*352)) {
            var x = 12
            while x < 628 {
                let start = x
                while x < 628 {
                    let (r,g,b) = rgb(x,y)
                    if min(r,g,b) < 148 || max(r,g,b) < 203 { break }
                    x += 1
                }
                let length = x - start
                if (2...34).contains(length) {
                    let mid = (x + start)/2
                    if abs(mid - 320) >= 16, light(mid,y-8) < 140, light(mid,y+8) < 155,
                       !points.suffix(24).contains(where: { abs(Int($0.x)-mid) <= 5 && y-Int($0.y) < 8 }) {
                        points.append(CGPoint(x: mid,y: y))
                        if points.count > 90 { return nil }
                    }
                }
                x += 1
            }
        }
        guard points.count >= 4 else { return nil }
        var best: CGRect?
        var bestScore = 0.0
        for sign in [-1.0, 1.0] {
            let side = points.filter { ($0.x-320)*sign > 0 }.sorted { abs($0.x-320) < abs($1.x-320) }
            for a in side where abs(a.x-320) < 146 {
                for b in side where (b.x-a.x)*sign >= 86 && abs(b.y-a.y) <= 22 {
                    let slope = (b.y-a.y)/(b.x-a.x)
                    var last = a.x, count = 1
                    for q in side where (q.x-last)*sign >= 9 && (b.x-q.x)*sign >= 0 {
                        guard abs(q.y-a.y-slope*(q.x-a.x)) < 5 else { continue }
                        if abs(q.x-last) > 100 { break }
                        last = q.x; count += 1
                    }
                    guard count >= 4, last == b.x else { continue }
                    let box = CGRect(x: min(a.x,b.x)/640, y: (min(a.y,b.y)-7)/352,
                                     width: abs(b.x-a.x)/640, height: (abs(a.y-b.y)+14)/352)
                    let overlap = prior.map { Decoder.iou(box, $0) } ?? 0
                    let score = box.width + 0.25 * overlap
                    if score > bestScore { best = box; bestScore = score }
                }
            }
        }
        return best
    }
}

/// Display-only observations. A prior pair defines small search corridors,
/// never the endpoints or existence of a new segment.
struct StripeFragment {
    let start: CGPoint
    let end: CGPoint
}

struct StripeSearch {
    private var reference: Lanes?
    private var timestamp = -Double.infinity

    mutating func observe(_ frame: Pixels, state: RoadState, mount: Mount, time: Double) -> [StripeFragment] {
        guard time.isFinite, mount.reviewBottom != nil, mount.calibrated, state.hasModel,
              !state.poseMismatch else { self = StripeSearch(); return [] }
        if let lanes = state.lanes {
            reference = mount.matchesRoad(lanes) ? lanes : nil
            timestamp = time
            return []
        }
        guard let reference, time > timestamp, time - timestamp <= 0.25 else {
            self = StripeSearch(); return []
        }
        return [reference.left, reference.right].compactMap { line in
            guard !state.markings.contains(where: { $0.slope * line.slope > 0 }) else { return nil }
            return frame.fragment(near: line, horizon: mount.horizon, bottom: state.visibleBottom, cars: state.boxes)
        }
    }
}

extension Pixels {
    func fragment(near line: Boundary, horizon: Double, bottom: Double, cars: [CGRect]) -> StripeFragment? {
        let w = Double(width), h = Double(height)
        let top = Int(ceil((horizon + 0.04) * h))
        let stop = Int(min(0.94, bottom) * h)
        guard top >= 0, top < stop else { return nil }
        var run = [CGPoint](), best = [CGPoint]()
        for row in top..<stop {
            let y = Double(row) / h
            let x = Int(line.x(y) * w)
            let r = max(4, Int((y - horizon) * w * 0.085))
            var winner: Int?, score = 20
            for px in (x-7)...(x+7) where px >= r && px+r < width {
                let (red,green,blue) = rgb(px,row)
                guard min(red,green) > 55, abs(red-green) < 40, blue > 45 || red > blue+35 else { continue }
                let contrast = light(px,row) - max(light(px-r,row),light(px+r,row))
                guard contrast > score,
                      !cars.contains(where: { $0.insetBy(dx: -0.004,dy: -0.004).contains(CGPoint(x: Double(px)/w,y:y)) }) else { continue }
                score = contrast; winner = px
            }
            guard let winner else { run.removeAll(keepingCapacity: true); continue }
            let point = CGPoint(x: Double(winner)/w, y: y)
            if let last = run.last, abs(point.x-last.x)*w > 5 { run.removeAll(keepingCapacity: true) }
            run.append(point)
            if run.count > best.count { best = run }
        }
        guard best.count >= 9, let a = best.first, let b = best.last else { return nil }
        let slope = (b.x-a.x)/(b.y-a.y)
        guard slope*line.slope > 0, abs(slope-line.slope) < 0.30,
              best.allSatisfy({ abs($0.x - a.x - slope*($0.y-a.y))*w < 4 }) else { return nil }
        return StripeFragment(start: a, end: b)
    }
}
// A passing vehicle can form a convincing edge for several frames.
// Compare current paint fits at two depths. Never draw the reference itself.
struct ReplayPaintHistory {
    private var previous: Lanes?
    private var confirmed = -Double.infinity

    mutating func select(_ pairs: [Lanes], singles: [Boundary], now: Double,
                         rescan: (Lanes) -> [Boundary]) -> [Boundary] {
        guard let prior = previous, now > confirmed, now - confirmed <= 0.35 else {
            previous = pairs.first
            confirmed = now
            if let first = pairs.first { return [first.left, first.right] }
            return Array(singles.prefix(1))
        }
        func agrees(_ line: Boundary) -> Bool {
            let old = line.slope < 0 ? prior.left : prior.right
            return abs(line.x(0.75) - old.x(0.75)) < 0.035 &&
                abs(line.x(0.62) - old.x(0.62)) < 0.028
        }
        if let pair = pairs.first(where: { agrees($0.left) && agrees($0.right) }) {
            previous = pair
            confirmed = now
            return [pair.left, pair.right]
        }
        let options = (pairs.flatMap { [$0.left, $0.right] } + singles + rescan(prior)).filter(agrees)
        guard let first = options.first else { return [] }
        if let other = options.first(where: { $0.slope * first.slope < 0 }) {
            let l = first.slope < 0 ? first : other
            let r = first.slope < 0 ? other : first
            let pair = Lanes(left: l, right: r)
            if abs(pair.vanishingY - prior.vanishingY) < 0.035,
               abs(l.x(pair.vanishingY) - 0.5) < 0.09,
               (0.39...1.29).contains(pair.width(1)) {
                previous = pair
                confirmed = now
                return [l,r]
            }
        }
        return [first]
    }
}

// Look for a persistent dark step below the road before
// rejecting an ambiguous, low-confidence box attached to the image edges.
struct HoodEvidence {
    private var row: Int?
    private var count = 0
    private var last = -Double.infinity

    mutating func observe(_ frame: Pixels, at time: Double) -> Double? {
        guard frame.width == 640, frame.height == 352, time.isFinite else {
            self = HoodEvidence()
            return nil
        }
        var best = 0
        var candidate: Int?
        for y in stride(from: 230, through: 304, by: 2) {
            var left = 0, right = 0
            for x in stride(from: 80, through: 560, by: 24) {
                let above = frame.light(x, y-4) + frame.light(x, y-2)
                let below = frame.light(x, y+2) + frame.light(x, y+4)
                guard above - below >= 28, below < 144 else { continue }
                // A thin shadow or a crosswalk edge should not suppress a vehicle.
                let deep = frame.light(x,y+12) + frame.light(x,y+20)
                guard above - deep >= 18, deep < 168 else { continue }
                if x < 320 { left += 1 } else { right += 1 }
            }
            if left >= 3, right >= 3, left + right >= 8, left + right > best {
                candidate = y
                best = left + right
            }
        }
        guard let y = candidate else { self = HoodEvidence(); return nil }
        let stable = time > last && time - last <= 0.25 && row.map { abs($0 - y) <= 6 } == true
        count = stable ? min(count + 1, 3) : 1
        last = time
        if !stable { row = y }
        return count == 3 ? Double(y) / 352 : nil
    }

    // A live rejection must already be ineligible for geometric ranging.
    static func rejectsLive(_ d: Detection, edge: Double?) -> Bool {
        let b = d.rect
        return (b.maxY >= 0.98 || b.minX <= 0.01 || b.maxX >= 0.99) && rejects(d, edge: edge)
    }

    static func rejects(_ d: Detection, edge: Double?) -> Bool {
        guard let edge, d.kind != .signal, d.score < 0.65 else { return false }
        let b = d.rect
        return b.minY >= 0.54 && b.minY < 0.60 && b.maxY >= 0.97 &&
            b.width >= 0.72 && b.width > 1.65 * b.height &&
            (b.minX <= 0.02 || b.maxX >= 0.98) &&
            abs(b.midX - 0.5) < 0.18 && abs(b.midY - edge) < 0.055
    }
}

extension PaintTrace {
    // Width is piecewise linear. Inspect every knot on both sides so that a
    // crossing between sparse display samples cannot be missed.
    static func compatible(_ left: PaintTrace, _ right: PaintTrace) -> Bool {
        guard left.index == 0, right.index == 1, left.ordered, right.ordered,
              let a = left.points.first, let b = right.points.first,
              let c = left.points.last, let d = right.points.last else { return false }
        let start = max(a.y,b.y), end = min(c.y,d.y)
        guard end-start >= 0.05 else { return false }
        var i = 0, j = 0, widest: CGFloat = 0
        let rows = (left.points + right.points).map { $0.y }.sorted()
        for y in rows where y >= start && y <= end {
            guard let l = left.sampleX(at:y,cursor:&i), let r = right.sampleX(at:y,cursor:&j),
                  r-l > 0.015, r-l >= widest-0.025 else { return false }
            widest = max(widest,r-l)
        }
        return true
    }
}

// Replay experiment. Five rows along a seed tangent, nine columns across it.
enum LanePatch {
    static func logit(_ values: [Float]) -> Float {
        guard values.count == 45 else { return -.infinity }
        typealias W = LanePatchWeights
        let mean = values.reduce(0,+)/45
        var score = W.bias2[0]
        for j in 0..<12 {
            var sum = W.bias0[j]
            for k in 0..<45 {
                sum += W.weight0[45*j+k] * max(-2,min(2,(values[k]-mean)/48))
            }
            score += W.weight2[j]*max(0,sum)
        }
        return score
    }
}

extension Pixels {
    func patchHits(seed: Boundary, horizon: Double, bottom: Double, masks: [CGRect]) -> [CGPoint] {
        guard width == 640, height == 352, seed.slope.isFinite, abs(seed.slope) <= 2,
              (0.2...0.7).contains(horizon), (0.45...1).contains(bottom) else { return [] }
        var hits = [CGPoint]()
        var samples = [Float](repeating:0,count:45)
        let start = Int((horizon+0.04)*352)
        let stop = Int(min(bottom,horizon+0.38)*352)-5
        for y in Swift.stride(from:start,to:stop,by:3) {
            let v = Double(y)/352, predicted = seed.x(v)
            guard (0.04...0.96).contains(predicted) else { continue }
            let center = Int((predicted*640).rounded())
            let corridor = CGRect(x:Double(center-44)/640,y:Double(y-5)/352,width:88.0/640,height:10.0/352)
            guard !masks.contains(where:{ $0.intersects(corridor) }) else { continue }
            var candidates = [(Int,Float)]()
            for x in (center-18)...(center+18) where x >= 24 && x < 616 {
                let l = light(x,y)
                guard l > 60, l-min(light(x-7,y),light(x+7,y)) > 14,
                      l >= light(x-1,y), l >= light(x+1,y) else { continue }
                for j in -2...2 {
                    let u = x + Int((seed.slope*Double(j*2)*640/352).rounded())
                    for i in -4...4 { samples[(j+2)*9+i+4] = Float(light(u+2*i,y+2*j)) }
                }
                let score = LanePatch.logit(samples)
                if score > 3 { candidates.append((x,score)) }
            }
            guard let best = candidates.max(by:{ $0.1 < $1.1 }),
                  !candidates.contains(where:{ abs($0.0-best.0)>7 && $0.1 >= best.1-2 }) else { continue }
            hits.append(CGPoint(x:Double(best.0)/640,y:v))
        }
        return hits
    }
}

extension LanePatch {
    static func fit(_ hits: [CGPoint], index: Int, seed: Boundary) -> PaintTrace? {
        guard hits.count >= 12, let first = hits.first, let last = hits.last,
              last.y-first.y >= 0.13, zip(hits,hits.dropFirst()).allSatisfy({ $1.y > $0.y }) else { return nil }
        let span = Double(last.y-first.y)
        func t(_ p: CGPoint) -> Double { (p.y-first.y)/span }
        func offset(_ p: CGPoint) -> Double { p.x-seed.x(p.y) }
        // Median offsets in three bands keep an isolated highlight from steering the curve.
        var anchors = [(Double,Double)]()
        for middle in [0.1,0.5,0.9] {
            let group = hits.filter { abs(t($0)-middle) <= 0.12 }
            guard group.count >= 3 else { return nil }
            let i = group.count/2
            let sample = group.sorted { offset($0) < offset($1) }[i]
            anchors.append((t(sample),offset(sample)))
        }
        let (a,u) = anchors[0], (b,v) = anchors[1], (c,w) = anchors[2]
        let slope = (v-u)/(b-a)
        let bend = ((w-v)/(c-b)-slope)/(c-a)
        guard abs(bend) < 0.10 else { return nil }
        func dx(_ x: Double) -> Double { u+(x-a)*(slope+bend*(x-b)) }
        let support = hits.filter { abs(offset($0)-dx(t($0))) <= 0.009 }
        guard support.count >= 12, support.count*5 >= hits.count*4,
              let lo = support.first, let hi = support.last, hi.y-lo.y >= 0.13,
              !zip(support,support.dropFirst()).contains(where:{ $1.y-$0.y > 0.038 }) else { return nil }
        let points = support.map { p in CGPoint(x:seed.x(p.y)+dx(t(p)), y:p.y) }
        guard points.allSatisfy({ abs(offset($0)) < 0.032 }) else { return nil }
        return PaintTrace(index:index,style:.uncertain,points:points,bend:bend)
    }
}

struct PatchWatch {
    private var previous = [PaintTrace]()
    private var last = -Double.infinity

    mutating func update(_ traces: [PaintTrace], time: Double) -> [PaintTrace] {
        guard time.isFinite, !traces.isEmpty, traces.count <= 2,
              traces.allSatisfy({ $0.ordered && ($0.index == 0 || $0.index == 1) }) else {
            self = Self()
            return []
        }
        if traces.count == 2 {
            guard let l = traces.first(where:{ $0.index == 0 }),
                  let r = traces.first(where:{ $0.index == 1 }),
                  abs(l.bend-r.bend) < 0.06, PaintTrace.compatible(l,r) else {
                self = Self()
                return []
            }
        }
        defer { previous = traces; last = time }
        guard time > last, time-last <= 0.2 else { return [] }
        return traces.filter { line in
            guard let old = previous.first(where:{ $0.index == line.index }) else { return false }
            return abs(old.bend-line.bend) < 0.05 && line.agrees(with:old)
        }
    }
}
