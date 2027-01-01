import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

var count = 0
var failures = 0
func expect(_ condition: @autoclosure () -> Bool, _ name: String) {
    count += 1
    if condition() { print("PASS \(name)") }
    else { print("FAIL \(name)"); failures += 1 }
}
func close(_ x: Double?, _ y: Double, tolerance: Double = 0.01) -> Bool { abs((x ?? -.infinity) - y) < tolerance }
expect(close(Driving.speed(mps: 25, accuracy: 1, age: 1), 90), "GPS converts speed")
expect(Driving.speed(mps: -1, accuracy: 0, age: 0) == nil, "invalid speed")
expect(Driving.speed(mps: 18, accuracy: -1, age: 0) == nil, "unavailable accuracy")
expect(Driving.speed(mps: 18, accuracy: 4, age: 0) == nil, "poor accuracy")
expect(Driving.speed(mps: 18, accuracy: 2, age: 5) == nil, "expired GPS")
expect(Driving.speed(mps: 18, accuracy: 2, age: 1.61) == nil, "GPS expires before stale speed can remain visible")
expect(close(Driving.speed(mps: 18, accuracy: 2, age: 1.6), 64.8), "GPS at expiry boundary remains usable")
expect(Driving.speed(mps: .nan, accuracy: 1, age: 0) == nil, "invalid float")
expect(Driving.reference(kmh: 72, seconds: 3) == 60, "reference distance at 72 km/h")
expect(Driving.reference(kmh: 0, seconds: 3) == nil, "no reference at standstill")
var prefs = Settings()
var scenario = RoadState(distance: 12, lamp: .red, edge: .left)
expect(Driving.alert(scenario, kmh: 60, settings: prefs) == .near, "gap warning takes priority")
expect(Driving.alert(scenario, kmh: nil, settings: prefs) == nil, "invalid speed suppresses warnings")
prefs.gapWarning = false
expect(Driving.alert(scenario, kmh: 55, settings: prefs) == .left, "lane warning")
expect(Driving.alert(scenario, kmh: 49, settings: prefs) == .light, "low speed lane suppression")
expect(Driving.alert(scenario, kmh: 0, settings: prefs) == nil, "stopped suppression")
prefs.speedLimit = 80
expect(Driving.alert(RoadState(), kmh: 81, settings: prefs) == .speed, "speed reminder")

let sample = [3709: [1.28473, 0.69721, 2.4513, 1.3275, 0.8483, 0.0, 0.0, 0.0],
              3750: [0.21284, -0.3028, 2.4224, 1.31869, 0.8533, 0.0, 0.0, 0.0]]
let results = Decoder.decode { row,col in sample[row]?[col] ?? 0 }
expect(results.count == 1 && results.first?.kind == .car, "NMS merges detections from YOLOX sample photo")
expect(close(results.first.map { Double($0.rect.midX) }, 0.7553), "raw box position decoded")
expect(Decoder.decode { _,_ in 0 }.isEmpty, "empty model prediction")
let mount = Mount(calibrated: true)
let lines = Lanes(left: Boundary(slope: -0.7, intercept: 0.822), right: Boundary(slope: 0.7, intercept: 0.178))
let rect = CGRect(x: 0.466, y: 0.45, width: 0.068, height: 0.096)
expect(close(mount.range(to: rect, lanes: lines), 19.9, tolerance: 0.1), "ground plane range")
expect(Mount().range(to: rect, lanes: lines) == nil, "calibration required")
expect(mount.range(to: rect.offsetBy(dx: 0.14, dy: 0), lanes: lines) == nil, "adjacent lane ignored")
expect(mount.range(to: rect.offsetBy(dx: 0, dy: -0.07), lanes: lines) == nil, "near-horizon range rejected")
expect(Mount(horizon: 0.39, calibrated: true).range(to: rect, lanes: lines) == nil, "pitch mismatch rejected")
expect(mount.range(to: CGRect(x: 0.35,y: 0.3,width: 0.3,height: 0.246), lanes: lines) == nil, "implausible car width ignored")

func road(_ left: Double = -0.7, _ right: Double = 0.7, withLamp: Bool = true) -> [UInt8] {
    var frame = [UInt8](repeating: 45, count: 640 * 352 * 4)
    for y in 185...337 {
        for slope in [left,right] {
            let center = Int((0.5 + slope * (Double(y) / 352 - 0.46)) * 640)
            for x in center-2...center+2 where x >= 0 && x < 640 {
                let p = (y * 640 + x) * 4
                for c in 0...2 { frame[p+c] = 250 }
            }
        }
    }
    if withLamp {
        for y in 72...78 {
            for x in 318...324 { frame[(y * 640 + x) * 4 + 2] = 238 }
        }
    }
    return frame
}
var tracker = RoadTracker()
let detection = Detection(rect: rect, kind: .car, score: 0.8)
let lamp = Detection(rect: CGRect(x: 0.48, y: 0.19, width: 0.04, height: 0.08), kind: .signal, score: 0.7)
func process(_ frame: [UInt8], _ timestamp: Double, _ objects: [Detection]? = [detection,lamp]) -> RoadState {
    frame.withUnsafeBufferPointer { buffer in
        let p = Pixels(data: buffer.baseAddress!, stride: 2560, width: 640, height: 352)
        return tracker.analyze(p, objects: objects, mount: mount, now: timestamp)
    }
}
let clear = road()
let one = process(clear, 0)
expect(close(one.lanes?.offset, 0, tolerance: 0.015), "lane paint recovered from BGRA bytes")
expect(one.lamp == nil && one.distance == nil, "single-frame detection suppressed")
_ = process(clear, 0.2)
let three = process(clear, 0.4)
expect(three.lamp == .red, "stable red in signal ROI")
expect(close(three.distance, 19.9, tolerance: 0.1), "three-frame gap confirmed")
expect(process(clear, 0.6, []).distance == nil, "immediate loss of target")
expect(process(clear, 0.8, nil).hasModel == false, "model failure visible")
let shifted = road(-1.15,0.33,withLamp: false)
_ = process(shifted, 1)
_ = process(shifted, 1.2)
expect(process(shifted, 1.4).edge == .right, "departure toward right boundary")
expect(process(shifted, 3.4).edge == nil, "stale tracker resets")
expect(process([UInt8](repeating: 0, count: clear.count), 3.6).lanes == nil, "blank image rejects lane")
func paint(_ arrow: Arrow) -> [Bool] {
    var mask = [Bool](repeating: false, count: 48 * 144)
    for y in 30...85 {
        for x in 22...26 { mask[y * 48 + x] = true }
        for x in 7...41 {
            let hit: Bool
            switch arrow {
            case .straight: hit = y < 50 && abs(x-24) < (y-29)/2
            case .left: hit = (x <= 18 && abs(y-42) < x-7) || (x <= 25 && x > 15 && abs(y-42) < 3)
            case .right: hit = (x >= 30 && abs(y-42) < 41-x) || (x >= 23 && x < 32 && abs(y-42) < 3)
            }
            if hit { mask[y * 48 + x] = true }
        }
    }
    return mask
}
for direction in Arrow.allCases { expect(Paint.classify(paint(direction), width: 48) == direction, "paint \(direction.rawValue)") }
expect(Paint.classify(Array(repeating: false, count: 6912), width: 48) == nil, "no arrow false positive on blank frame")

let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let store = ClipStore(directory: folder)
try store.prepare()
let url = folder.appendingPathComponent("a.mov")
try Data([1,2,3]).write(to: url)
try Data([4]).write(to: folder.appendingPathComponent("Writing-unfinished.mov"))
let files = try store.list()
expect(files.count == 1 && files[0].bytes == 3, "index stored clips")
expect(!files.contains { $0.url.lastPathComponent.hasPrefix("Writing-") }, "unfinished movie excluded from deletion policy")
try store.toggleProtection(files[0])
let locked = try store.list()
expect(locked.first?.pinned == true, "lock stored clips")
try FileManager.default.removeItem(at: folder)
func clip(_ n: Int, _ pinned: Bool = false) -> Clip {
    Clip(url: folder.appendingPathComponent((pinned ? "Keep-" : "") + "\(n).mov"),date: Date(timeIntervalSince1970: Double(n)), bytes: 50_000_000)
}
let clips = [clip(3), clip(1,true), clip(2)]
let evict = try ClipStore.removals(clips, limit: 200_000_000, free: 1_000_000_000)
expect(evict == [clip(2)], "oldest unprotected segment selected")
let shortage = try? ClipStore.removals(clips, limit: 120_000_000, free: 1_000_000_000)
expect(shortage == nil, "cannot remove protected segment")
let lowDisk = try? ClipStore.removals(clips, limit: 8_000_000_000, free: 100_000_000)
expect(lowDisk == nil, "disk reserve enforced before deleting clips")
var tripMeter = TripMeter()
let epoch = Date(timeIntervalSince1970: 0)
expect(tripMeter.summary(start: epoch, elapsed: 4).average == nil, "no GPS means no average")
tripMeter.observe(kmh: 36, at: 0)
tripMeter.observe(kmh: 72, at: 2)
expect(close(tripMeter.meters, 30), "trapezoidal integration of two GPS samples")
tripMeter.observe(kmh: 140, at: 2)
tripMeter.observe(kmh: 36, at: 10)
expect(close(tripMeter.peak, 72) && close(tripMeter.sampled, 2), "ignore duplicate and discontinuous samples")
tripMeter.observe(kmh: nil, at: 11)
tripMeter.observe(kmh: 54, at: 12)
expect(close(tripMeter.meters, 30), "loss of GPS breaks integration")
expect(tripMeter.mark(.left, at: 5) && !tripMeter.mark(.left, at: 9), "deduplicate repeated alerts")
expect(!tripMeter.restDue(elapsed: 1800, minutes: 0), "rest reminder disabled")
expect(tripMeter.restDue(elapsed: 1800, minutes: 30) && !tripMeter.restDue(elapsed: 1801, minutes: 30), "rest reminder fires once")
let trip = tripMeter.summary(start: epoch, elapsed: 12)
expect(close(trip.average, 54) && trip.reminders == 1, "trip average uses reliable sample duration")
expect(Trip.csv([trip]).contains("1970-01-01T00:00:00Z,12,2.00,0.03,54.00,72.00,1"), "CSV uses fixed units and UTC")
let restoredTrip = try JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(trip))
expect(trip == restoredTrip, "trip summary round-trip")
var history = [Trip]()
for i in 0..<65 { history = Trip.adding(tripMeter.summary(start: epoch, elapsed: i), to: history) }
expect(history.count == 60 && history.first?.seconds == 64 && history.last?.seconds == 5, "history bounded to latest sixty")
expect(Trip.clock(3723) == "01:02:03", "duration formatting")

var utc = Calendar(identifier: .gregorian)
utc.timeZone = TimeZone(secondsFromGMT: 0)!
expect(Trip.timeOfDay(Date(timeIntervalSince1970: 7 * 3600 + 120), calendar: utc) == "07:02", "zero-pad dashboard minutes")
expect(Trip.timeOfDay(Date(timeIntervalSince1970: 86400), calendar: utc) == "00:00", "dashboard midnight")
let poi = Companions.amap(" 滨江 + 科技园&一号门 ")
let entries = poi.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems }
expect(poi?.scheme == "iosamap" && poi?.host == "poi", "AMap iOS search URI")
expect(entries?.count == 2 && entries?.last?.value == "滨江 + 科技园&一号门", "search uses one encoded name without coordinates")
expect(Companions.amap("   ") == nil, "reject empty POI")
expect(Companions.musicLink("分享歌单 https://music.163.com/#/playlist?id=123 （网易云音乐）")?.fragment == "/playlist?id=123", "music share text includes fragment")
expect(Companions.musicLink("https://163cn.tv/abcdef") != nil, "short share link")
expect(Companions.musicLink("https://music.163.com.bad.example/playlist?id=1") == nil, "reject lookalike domain")
expect(Companions.musicLink("https://evil@music.163.com/abc") == nil, "reject credentials")
expect(Companions.musicLink("http://music.163.com/x") == nil, "reject insecure music link")
expect(RecordingPolicy(allowed: false, auto: true) == .off, "master recording switch overrides auto")
expect(RecordingPolicy(allowed: false, auto: false) == .off, "master switch prohibits manual recording too")
expect(RecordingPolicy(allowed: true, auto: false) == .manual, "record manually")
expect(RecordingPolicy(allowed: true, auto: true) == .automatic, "start recording on monitoring")
// Synthetic pinhole projection of straight parallel lines 3.5 m apart.
let visualMount = Mount(height: 1.4, horizon: 0.5, calibrated: true, measureMotion: true)
let slope = 3.5 * 9.0 / 16 / 1.4 / 2
let centered = Lanes(left: Boundary(slope: -slope, intercept: 0.5 + slope/2),
                     right: Boundary(slope: slope, intercept: 0.5 - slope/2))
var calibration = LaneCalibration()
for i in 0..<11 {
    let early = calibration.observe(centered, mount: visualMount, at: Double(i)/5)
    if i == 10 { expect(early == nil, "wait for twelve stable observations") }
}
let fit = calibration.observe(centered, mount: visualMount, at: 2.2)
expect(close(fit?.height, 1.4) && close(fit?.horizon, 0.5), "camera height and horizon from lane scale")
expect(calibration.observe(nil, mount: visualMount, at: 2.4) == nil, "no calibration without lane pair")
expect(calibration.observe(centered, mount: visualMount, at: 2.6) == nil, "lost lanes clear calibration window")

// Project the same nonperiodic ground texture after a known translation.
func texture(_ metres: Double, height: Double = 1.4, horizon: Double = 0.5, laneWidth: Double? = nil) -> [UInt8] {
    let fy = 0.5 / tan(68 * Double.pi / 360) * 16 / 9
    let pitch = atan((0.5 - horizon) / fy)
    var image = [UInt8](repeating: 0, count: 640 * 352 * 4)
    for y in 0..<352 {
        let row = (Double(y) + 0.5) / 352
        guard row > horizon + 0.012 else { continue }
        let z = height * (fy - (row - 0.5) * tan(pitch)) / (row - horizon) + metres
        let tone = UInt8(95 + 33 * sin(z * 2.79) + 25 * sin(z * 4.8) + 32 * sin(z * 0.97 + z*z*0.09))
        let halfWidth = 320 * (laneWidth ?? 0) * 9 / 16 * cos(pitch) * (row - horizon) / height
        for x in 0..<640 {
            let at = (y * 640 + x)*4
            let mark = laneWidth != nil && abs(abs(Double(x)-320) - halfWidth) < 2.7
            let value: UInt8 = mark ? 250 : tone
            image[at] = value; image[at+1] = value; image[at+2] = value
        }
    }
    return image
}
var motion = VisualMotion()
func estimate(_ data: [UInt8], _ t: Double, blocked: Bool = false, lines: Lanes? = centered) -> Double? {
    data.withUnsafeBufferPointer {
        let frame = Pixels(data: $0.baseAddress!, stride: 2560, width: 640, height: 352)
        return motion.measure(frame, lanes: lines, mount: visualMount,
                              cars: blocked ? [CGRect(x: 0,y: 0,width: 1,height: 1)] : [], at: t)
    }
}
let visualResults = (0...3).map { estimate(texture(Double($0)*3), Double($0)*0.2) }
expect(visualResults[0] == nil && visualResults[2] == nil, "reject unconfirmed visual speed")
expect(close(visualResults.last!, 54, tolerance: 3), "visual 3 m shift per 200 ms gives 54 km/h")
expect(estimate(texture(12), 0.8, blocked: true) == nil, "mask vehicles from motion")
expect(estimate(texture(15), 1, lines: nil) == nil, "no motion without marked lane")
expect(estimate(texture(18), 2.4) == nil, "no speed across time discontinuity")
let plain = [UInt8](repeating: 100, count: 640*352*4)
let flat = (0...4).map { estimate(plain, 3 + Double($0)/5) }
expect(flat.allSatisfy { $0 == nil }, "textureless ground suppressed")
let parked = (0...4).map { estimate(texture(0), 5 + Double($0)/5) }
expect(parked.allSatisfy { $0 == nil }, "stationary scene does not imply forward travel")
var visualWarning = scenario
visualWarning.visualSpeed = 80
expect(Driving.alert(visualWarning, kmh: nil, settings: prefs) == nil, "visual speed never authorizes alerts")

// Exercise the entire BGRA -> lane fit -> mount suggestion -> visual speed path.
// A different pitch from the initial slider must not require a manual seed.
func checkCameraProjection(height: Double, horizon: Double, width: Double) {
    var engine = RoadTracker()
    var camera = Mount(horizon: 0.59, laneWidth: width)
    func analyze(_ distance: Double, _ time: Double, model: Bool = true) -> RoadState {
        let data = texture(distance, height: height, horizon: horizon, laneWidth: width)
        return data.withUnsafeBufferPointer { buffer in
            let pixels = Pixels(data: buffer.baseAddress!, stride: 2560, width: 640, height: 352)
            return engine.analyze(pixels, objects: model ? [] : nil, mount: camera, now: time)
        }
    }
    let parked = (0..<12).map { analyze(0, Double($0) / 5) }
    let fit = parked.last?.suggestion
    expect(close(fit?.height, height, tolerance: 0.03) && close(fit?.horizon, horizon, tolerance: 0.008),
           "recover camera pose from marked road at \(height) m")
    guard let fit else { return }
    camera.height = fit.height
    camera.horizon = fit.horizon
    camera.calibrated = true
    camera.measureMotion = true
    let series = (0...6).compactMap { analyze(Double($0) * 2, 3 + Double($0)/5).visualSpeed }
    expect(series.count >= 3 && series.allSatisfy { close($0, 36, tolerance: 3) },
           "use recovered pose for 36 km/h motion at \(height) m")
    expect(analyze(14, 4.4, model: false).visualSpeed == nil,
           "discard motion without vehicle mask at \(height) m")
}
checkCameraProjection(height: 1.2, horizon: 0.40, width: 3.2)
checkCameraProjection(height: 1.65, horizon: 0.52, width: 3.7)
var vibrating = LaneCalibration()
let unsettled = (0..<24).compactMap {
    vibrating.observe($0.isMultiple(of: 2) ? lines : centered, mount: visualMount, at: Double($0)/5)
}
expect(unsettled.isEmpty, "reject unstable horizon despite consistent lane width")

let legacy = Data(#"{"seconds":4,"laneWarning":true,"gapWarning":false,"redWarning":true,"speak":false,"speedLimit":90,"autoRecord":false,"quotaGB":8,"height":1.51,"horizon":0.43}"#.utf8)
var garage = try JSONDecoder().decode(Settings.self, from: legacy)
expect(garage.vehicles.selected == Vehicles.standard && garage.height == 1.51, "legacy vehicle preferences")
garage.selectVehicle("suv")
expect(garage.height == Mount().height && garage.seconds == 4 && !garage.speak, "fresh style preserves global preferences")
garage.height = 1.62
garage.horizon = 0.42
expect(garage.addVehicle("  蔚来   ES6 "), "add specific model")
let carID = garage.vehicles.selected.id
expect(!garage.addVehicle("蔚来 es6") && !garage.addVehicle("SUV") && !garage.addVehicle("  "), "reject duplicate and empty models")
garage.height = 1.45
garage = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(garage))
expect(garage.vehicles.selected.title == "蔚来 ES6" && garage.height == 1.45, "persist named vehicle")
garage.selectVehicle("suv")
expect(garage.height == 1.62 && garage.horizon == 0.42, "restore independent calibration")
garage.selectVehicle(carID)
garage.removeVehicle(carID)
expect(garage.vehicles.custom.isEmpty && garage.height == 1.51 && garage.horizon == 0.43, "remove current car restores legacy calibration")
garage.removeVehicle("standard")
garage.selectVehicle(carID)
expect(garage.vehicles.selected == Vehicles.standard && garage.speedLimit == 90, "ignore invalid vehicle changes")
let reportDate = Date(timeIntervalSince1970: 40 * 86400 + 600)
func sampleDay(_ day: Int) -> Trip {
    let start = Date(timeIntervalSince1970: Double(40 - day) * 86400.0)
    let sampled: Double = day == 0 ? 50 : 100
    let peak: Double = day == 0 ? 45 : 30
    return Trip(id: UUID(), start: start, seconds: 100, meters: 500, sampledSeconds: sampled, peak: peak, reminders: 2)
}
let days: [Trip] = [0, 6, 7, 29, 30].map(sampleDay)
let recent = TripPeriod.week.filter(days, now: reportDate, calendar: utc)
expect(recent.count == 2, "seven local dates including today")
expect(TripPeriod.today.filter(days, now: reportDate, calendar: utc).count == 1, "today starts at midnight")
expect(TripPeriod.month.filter(days, now: reportDate, calendar: utc).count == 4, "rolling thirty dates")
expect(TripPeriod.all.filter(days) == days, "all history unchanged")
let stats = TripTotals(recent)
expect(stats.coverage == 75 && stats.average == 24, "time weighted speed and GPS coverage")
expect(stats.peak == 45 && stats.alerts == 4 && stats.elapsed == 200, "aggregate reminders and peak")
expect(TripTotals([]).average == nil && TripTotals([]).coverage == nil, "empty report has no speed")
expect(Trip.csv(recent).split(whereSeparator: { $0.isNewline }).count == 3, "export only selected rows")
var identities = CarTracker()
let aBox = CGRect(x: 0.1, y: 0.3, width: 0.2, height: 0.2)
let bBox = aBox.offsetBy(dx: 0.5, dy: 0)
let pair = identities.update([aBox,bBox], at: 0)
let reverse = identities.update([bBox,aBox.offsetBy(dx: 0.01, dy: 0)], at: 0.1)
expect(reverse.map(\.id) == pair.reversed().map(\.id), "associate cars across detection order changes")
let ambiguous = identities.update([aBox,aBox], at: 0.2)
expect(Set(ambiguous.map(\.id)).count == 2 && !ambiguous.contains { $0.id == pair[0].id }, "ambiguous tracks receive fresh IDs")
expect(identities.update([aBox], at: 1)[0].id != ambiguous[0].id, "reset tracks after time gap")
var historyTTC = RangeHistory()
func observeRange(_ tick: Int, _ d: Double, _ id: Int = 1) -> Approach? {
    historyTTC.observe(id: id, distance: d, at: Double(tick)/10, stationary: false)
}
for i in 0..<8 { _ = observeRange(i, 30 - Double(i)) }
let approach = observeRange(8, 22)
expect(close(approach?.closing, 10) && close(approach?.ttc, 2.2), "linear approach at ten metres per second")
expect(observeRange(9, 21, 2) == nil, "no closing estimate across lead switch")
expect(observeRange(18, 12, 2) == nil, "reject missing observations")
for i in 20...32 { _ = observeRange(i, 15) }
expect(observeRange(33,15)?.ttc == nil, "steady range has no TTC")
func departures(_ stationary: Bool) -> Int {
    var history = RangeHistory()
    var total = 0
    for i in 0...50 {
        let d = 8 + max(0, Double(i-18)*0.15)
        if history.observe(id: 5, distance: d, at: Double(i)/10, stationary: stationary)?.moved == true { total += 1 }
    }
    return total
}
expect(departures(true) == 1 && departures(false) == 0, "lead start requires a confirmed stationary segment")
let scene3D = RoadSpace.project(three, boxes: [rect, rect.offsetBy(dx: 0.14, dy: 0)], mount: mount)
expect(scene3D?.cars.count == 2 && scene3D?.cars.first?.lead == true, "project lead and adjacent cars")
expect(close(scene3D?.cars.first?.z, three.distance ?? 0), "3D lead uses confirmed range")
expect((scene3D?.cars.last?.x ?? 0) > 3, "right side car projects right of ego")
expect(RoadSpace.project(three, boxes: [rect], mount: Mount()) == nil, "unverified camera hides 3D scene")
expect(RoadSpace.project(RoadState(), boxes: [rect], mount: mount) == nil, "missing lanes never generate a simulated road")
expect(RoadSpace.project(three, boxes: [rect], mount: Mount(horizon: 0.38, calibrated: true)) == nil, "suppress 3D with pitch mismatch")
let emptyScene = RoadSpace.project(three, boxes: [rect.offsetBy(dx: 0, dy: -0.15)], mount: mount)
expect(emptyScene?.cars.isEmpty == true && emptyScene?.demo == false, "ignore targets above horizon without adding demo traffic")
expect(RoadSpace.example(distance: 24, offset: -1).right < 1, "demo right drift shifts lane relative to ego")
func crossings(_ direction: Double, lost: Bool = false) -> [String] {
    var entry = EntryWatch()
    let track = Lanes(left: Boundary(slope: -0.5, intercept: 0.73), right: Boundary(slope: 0.5, intercept: 0.27))
    var events: [String] = []
    for (i, lane) in [-0.22, -0.14, -0.06, 0.02, 0.11, 0.19].enumerated() {
        let x = direction > 0 ? 0.35 + lane*0.30 : 0.65 - lane*0.30
        let box = CGRect(x: x-0.07, y: 0.60, width: 0.14, height: 0.16)
        let car = TrackedCar(id: lost && i >= 3 ? 2 : 1, rect: box)
        events += entry.update([car], lanes: track, time: Double(i)/10).values
    }
    return events
}
expect(crossings(1) == ["疑似左侧切入"], "left vehicle crosses into lane")
expect(crossings(-1) == ["疑似右侧切入"], "right vehicle crosses into lane")
expect(crossings(1, lost: true).isEmpty, "do not infer cut-in after ID change")
expect(SignCheck.value("60") == 60 && SignCheck.value("60m") == nil && SignCheck.value("160") == nil, "strict speed sign candidates")
expect(SignCheck.hasRim { x,y in abs(hypot(Double(x-48),Double(y-48))-29) < 2 }, "red sign rim")
expect(!SignCheck.hasRim { x,y in x < 44 }, "partial red region rejected")
expect(!SignCheck.hasRim { _,_ in true }, "solid red patch is not a sign rim")
var indexLog = ReviewLog()
for i in 0...5 { indexLog.record(["疑似红灯"], at: Double(i)) }
expect(indexLog.marks.count == 1, "merge continuous observations")
indexLog.discontinuity()
indexLog.record(["疑似红灯"], at: 0.5)
expect(indexLog.marks.count == 1, "avoid duplicate after seeking")
for i in 1...150 { indexLog.record(["行人"], at: Double(i*4)) }
expect(indexLog.marks.count == 100 && indexLog.marks.first?.time == 600, "bounded event log")
let labelAnchor = CGPoint(x: 160, y: 110)
let panelSize = CGSize(width: 320, height: 270)
let blocked = CGRect(x: 130, y: 99, width: 18, height: 20)
let newLabel = LabelPlacement.center(tip: labelAnchor, size: panelSize, obstacles: [blocked])
expect((newLabel?.y ?? 150) + 10 < blocked.minY, "label clears adjacent car")
expect(LabelPlacement.center(tip: labelAnchor, size: panelSize, obstacles: [CGRect(origin: .zero,size: panelSize)]) == nil, "hide label if no space")

func inspectImage(_ brightness: (Int,Int) -> UInt8) -> ViewCondition {
    let w = 160, h = 96
    var pixels = [UInt8]()
    for y in 0..<h {
        for x in 0..<w {
            let v = brightness(x,y)
            pixels.append(contentsOf: [v,v,v,255])
        }
    }
    return pixels.withUnsafeBufferPointer {
        Pixels(data: $0.baseAddress!, stride: w*4, width: w, height: h).condition()
    }
}
expect(inspectImage { _,_ in 3 } == .dark, "black frame suspends vision")
expect(inspectImage { _,_ in 252 } == .glare, "whiteout suspends vision")
expect(inspectImage { _,_ in 128 } == .covered, "featureless view classified as possible obstruction")
expect(inspectImage { x,_ in UInt8(x) } == .blurred, "smooth gradient lacks edges")
expect(inspectImage { x,_ in x%10 < 5 ? 16 : 60 } == .dim, "dim texture remains available")
expect(inspectImage { x,_ in x%10 < 5 ? 90 : 170 } == .normal, "lit texture accepted")
var imageGate = ImageGate()
expect(imageGate.check(.glare, time: 1) == .glare, "instant exposure rejection")
expect(imageGate.check(.normal, time: 1.1) == .recovering, "one good frame cannot restore vision")
expect(imageGate.check(.normal, time: 3) == .recovering, "discontinuity breaks recovery")
expect(imageGate.check(.normal, time: 3.6) == .normal, "stable recovery restores vision")
func attitude(_ degrees: Double, _ rotation: Double = 0) -> AttitudeSample {
    let angle = degrees * Double.pi / 180
    return AttitudeSample(gravity: SIMD3(cos(angle),sin(angle),0), rotation: rotation)
}
let level = attitude(0)
expect(close(attitude(6).roll, 6) && close(attitude(-7).angle(from: level), 7), "landscape tilt in degrees")
expect(close(attitude(180).roll, 0), "opposite landscape orientation is level")
var watch = MountWatch(origin: level)
expect(watch.observe(attitude(1,1), horizonError: nil, time: 0) == .moving, "suppress rapid camera rotation")
expect(watch.observe(level, horizonError: nil, time: 0.3) == .recovering, "wait for vibration to settle")
expect(watch.observe(level, horizonError: nil, time: 1) == nil, "recover transient shake")
for i in 0...12 { _ = watch.observe(attitude(5), horizonError: 0, time: 2 + Double(i)/5) }
expect(!watch.locked, "moderate tilt without lane shift does not latch")
for i in 0...12 { _ = watch.observe(attitude(5), horizonError: 0.05, time: 5 + Double(i)/5) }
expect(watch.locked && watch.observe(level, horizonError: 0, time: 9) == .shifted, "sustained combined shift needs parked recalibration")
var fallbackWatch = MountWatch(origin: nil)
expect(fallbackWatch.observe(nil, horizonError: 0.06, time: 0) == .tilted, "check horizon without motion sensor")
let quiet = three.suppressingVision(.shifted)
expect(quiet.vehicle == nil && quiet.lamp == nil && quiet.distance == nil && quiet.space == nil && quiet.visualSpeed == nil, "do not display stale visual signals")
expect(Driving.alert(quiet, kmh: 70, settings: Settings()) == nil, "suspended visuals cannot trigger road alerts")
expect(AnalysisRate.interval(heat: 0, lowPower: false) < AnalysisRate.interval(heat: 1, lowPower: false), "reduce inference load when warm")
expect(AnalysisRate.interval(heat: 0, lowPower: true) == 0.30 && AnalysisRate.interval(heat: 2, lowPower: true) == 0.4, "thermal limits override power saving")
var incident = IncidentMonitor()
expect(!incident.brake(kmh: 80, accuracy: 1, at: 1), "initial speed does not trigger braking")
expect(incident.brake(kmh: 60, accuracy: 1, at: 2), "reliable rapid speed loss marked")
expect(!incident.brake(kmh: 40, accuracy: 1, at: 3), "deduplicate consecutive braking")
expect(!incident.brake(kmh: 0, accuracy: 1, at: 14), "no braking across location outage")
_ = incident.brake(kmh: 60, accuracy: 0.8, at: 15)
_ = incident.brake(kmh: 45, accuracy: 2.5, at: 15.5)
expect(!incident.brake(kmh: 20, accuracy: 0.8, at: 16), "poor accuracy resets braking window")
expect(!incident.impact(g: 1.0, at: 1) && !incident.impact(g: 1.9, at: 2), "gravity and one moderate spike ignored")
expect(incident.impact(g: 1.9, at: 2.04), "two consecutive acceleration spikes")
expect(!incident.impact(g: 3.5, at: 2.3) && incident.impact(g: 3, at: 13), "impact cooldown")
var window = IncidentWindow()
window.mark(at: 48)
expect(window.includesNext(start: 60) && !window.includesNext(start: 61), "protect adjacent segment only within twelve seconds")
expect(IncidentWindow.includesPrevious(elapsed: 10) && !IncidentWindow.includesPrevious(elapsed: 15), "previous segment protection boundary")
let eventID = UUID()
let exampleEvent = TripEvent(id: UUID(), seconds: 10, title: TripEvent.impact, speed: 45, clipID: eventID, offset: 8)
let testClip = Clip(url: URL(fileURLWithPath: "/Keep-" + eventID.uuidString + ".mov"), date: Date(), bytes: 1)
expect(exampleEvent.clip(in: [testClip]) == testClip && exampleEvent.clip(in: []) == nil, "resolve pinned event clip and missing clip")
let encodedExample = try JSONEncoder().encode(Trip.example)
let savedExample = try JSONDecoder().decode(Trip.self, from: encodedExample)
expect(savedExample.events?.filter(\.mechanical).count == 2, "event report survives history restore")
let oldData = try JSONEncoder().encode(days[0])
let oldTrip = try JSONDecoder().decode(Trip.self, from: oldData)
expect(oldTrip.events == nil && oldTrip == days[0], "old trips without events decode")

func queueTrial(_ variant: String) -> [Int] {
    var watch = QueueWatch()
    var cues = [Int]()
    for i in 0...80 {
        let change = min(3, max(0, Double(i - (variant == "early" ? 12 : 32)) * 0.3))
        let width = variant == "fixed" ? 0.3 : 2.4 / (8 + change)
        let x = variant == "swap" && i >= 35 ? 0.7 : (variant == "drift" && i >= 35 ? 0.545 : 0.5)
        let box = CGRect(x: x - width/2, y: 0.45, width: width, height: width)
        var road = RoadState(vehicle: box, distance: 8 + change)
        if variant == "red" { road.lamp = .red }
        if variant == "dark" { road.condition = .dim }
        if variant == "loss" && i == 36 { road.vehicle = nil }
        let t = Double(i) * 0.1 + (variant == "delay" && i > 35 ? 1 : 0)
        if watch.observe(road, stopped: variant != "moving", at: t) { cues.append(i) }
    }
    return cues
}
let queueCues = queueTrial("normal")
expect(queueCues.count == 1 && (queueCues.first ?? 0) >= 44, "queue cue once after sustained movement")
for variant in ["fixed", "early", "swap", "red", "dark", "loss", "delay", "moving"] {
    expect(queueTrial(variant).isEmpty, "queue suppresses " + variant)
}

let mergeLanes = Lanes(left: Boundary(slope: -0.5, intercept: 0.73), right: Boundary(slope: 0.5, intercept: 0.27))
func liveMerge(_ side: Double, speed: Double?, dim: Bool = false) -> TrafficCue? {
    var monitor = TrafficWatch()
    var result: TrafficCue?
    for (i, lane) in [-0.22, -0.14, -0.06, 0.02, 0.11, 0.19].enumerated() {
        let x = side > 0 ? 0.35 + lane*0.30 : 0.65 - lane*0.30
        let box = CGRect(x: x-0.07, y: 0.60, width: 0.14, height: 0.16)
        let state = RoadState(condition: dim ? .dim : .normal, lanes: mergeLanes, boxes: [box])
        result = monitor.observe(state, speed: speed, at: Double(i)/10)
    }
    return result
}
expect(liveMerge(1, speed: 60)?.title == "疑似左侧切入", "live left merge with tracker")
expect(liveMerge(-1, speed: 15)?.title == "疑似右侧切入", "live right merge at threshold")
expect(liveMerge(1, speed: 14) == nil, "ignore parking speed")
expect(liveMerge(1, speed: nil) == nil, "require GPS")
expect(liveMerge(1, speed: 50, dim: true) == nil, "ignore poor visibility")
func closingTrial(_ rate: Double, interrupt: Bool = false) -> [Int] {
    var monitor = TrafficWatch()
    var hits = [Int]()
    for i in 0...15 {
        let t = Double(i)/10
        let box = CGRect(x: 0.4, y: 0.5, width: 0.2, height: 0.14 + t*0.03)
        let state = RoadState(lanes: mergeLanes, vehicle: box, distance: 30-rate*t, boxes: [box])
        if monitor.observe(state, speed: interrupt && i == 9 ? nil : 60, at: t) != nil { hits.append(i) }
    }
    if monitor.observe(RoadState(), speed: 60, at: 1.6) != nil { hits.append(16) }
    return hits
}
expect(closingTrial(10) == Array(11...15), "rapid closure persists before cue and clears on lost track")
expect(closingTrial(2).isEmpty && closingTrial(-8).isEmpty, "slow or receding traffic suppressed")
expect(closingTrial(10, interrupt: true).isEmpty, "GPS interruption clears approach history")
var coloredScene = RoadSpace.project(three, boxes: [rect], mount: mount)
coloredScene?.highlight(rect)
expect(coloredScene?.cars.first?.highlighted == true, "3D highlights matched vehicle")

func compareDecode(rowStep: Int, colStep: Int) -> Bool {
    var data = [Float](repeating: 0, count: Decoder.rows * rowStep + 1)
    let scores: [Float] = [0.319, 0.32, Float(0.32).nextUp, 0.42, Float(0.42).nextUp, 0.96, .nan, .infinity]
    for (index,row) in [0,81,160,499,2001,3519,3520,4399,4400,4619].enumerated() {
        let i = 1 + row * rowStep
        data[i] = 0.5; data[i+colStep] = 0.5
        data[i+(4+index%4)*colStep] = scores[index%8]
        data[i+7*colStep] = scores[(index+2)%8]
    }
    return data.withUnsafeBufferPointer { buf in
        let ptr = buf.baseAddress! + 1
        let a = Decoder.decode { Double(ptr[$0*rowStep + $1*colStep]) }
        let b = Decoder.decode(ptr, rowStep: rowStep, colStep: colStep)
        return !a.isEmpty && a.count == b.count && zip(a,b).allSatisfy {
            $0.kind == $1.kind && $0.score == $1.score && $0.rect == $1.rect
        }
    }
}
expect(compareDecode(rowStep: 8, colStep: 1), "unaligned contiguous decode matches scalar")
expect(compareDecode(rowStep: 11, colStep: 1), "padded row decode matches scalar")
expect(compareDecode(rowStep: 16, colStep: 2), "strided columns use scalar fallback")
let gib: UInt64 = 1 << 30
expect(AnalysisMode.automatic.resolved(memory: 4*gib) == .balanced, "small memory auto mode")
expect(AnalysisMode.automatic.resolved(memory: 8*gib) == .fast, "large memory auto mode")
expect(AnalysisMode.economy.resolved(memory: 8*gib) == .economy, "manual mode overrides hardware")
expect(AnalysisRate.interval(heat: 0, lowPower: false, mode: .fast) < 0.1, "fast rate")
expect(AnalysisRate.interval(heat: 1, lowPower: false, mode: .economy) == 0.26, "heat never speeds up economy mode")
expect(AnalysisMode.allCases.allSatisfy { AnalysisRate.interval(heat: 2, lowPower: true, mode: $0) == 0.4 }, "thermal cap in all modes")
var perfTest = FrameStats()
perfTest.append(start: 0, end: 0.05)
expect(perfTest.fps == nil, "no instantaneous FPS")
for i in 1...30 { perfTest.append(start: Double(i)/10, end: Double(i)/10 + 0.05) }
expect(close(perfTest.fps, 10) && close(perfTest.milliseconds, 50), "two second throughput and average delay")
perfTest.append(start: 5, end: 5.1)
expect(perfTest.fps == nil && close(perfTest.milliseconds, 100), "stale gap restarts measurement")
var offPrefs = Settings()
offPrefs.lensPosition = 21
offPrefs.selectVehicle("suv")
expect(offPrefs.lensPosition == 0, "new vehicle centered")
offPrefs.lensPosition = -80
expect(offPrefs.lensPosition == -40, "limit mount offset")
let offData = try JSONEncoder().encode(offPrefs)
offPrefs = try JSONDecoder().decode(Settings.self, from: offData)
offPrefs.selectVehicle("standard")
expect(offPrefs.lensPosition == 21, "offset survives persisted vehicle switch")
var shiftedMount = mount
shiftedMount.lateral = 0.35
expect(close(shiftedMount.vehicleOffset(lines), lines.offset - 0.1), "lens right moves estimated ego left")
let movedSpace = RoadSpace.project(three, boxes: [rect], mount: shiftedMount)
expect(close(movedSpace?.left, (scene3D?.left ?? 0) + 0.35) && close(movedSpace?.cars.first?.x, (scene3D?.cars.first?.x ?? 0) + 0.35), "road and cars shift together")
expect(close(movedSpace?.cars.first?.z, three.distance ?? 0), "offset preserves range")

let extraScores = Decoder.users { row, col in
    if row == 901 && col == 8 { return 0.85 }
    if row == 902 && col == 9 { return 0.75 }
    if row == 903 && col == 10 { return 0.67 }
    return 0
}
expect(extraScores.map(\.kind) == [.person,.bicycle,.motorcycle], "decode COCO person bicycle motorcycle")
expect(Decoder.users { _,_ in 0.49 }.isEmpty, "reject weak road user scores")
func walking(_ variant: String) -> [RoadUser] {
    var watch = CrossingWatch()
    var result = [RoadUser]()
    for (i, delta) in [-0.08,-0.055,-0.03,0.0,0.025,0.046].enumerated() {
        let x = variant == "right" ? 0.65-delta : 0.35+delta
        let box = CGRect(x:x-0.035,y:0.5,width:0.07,height:0.26)
        let item = Detection(rect:box,kind: variant == "switch" && i >= 4 ? .bicycle : .person,score:0.85)
        let data = variant == "lost" && i == 4 ? [] : (variant == "ambiguous" ? [item,item] : [item])
        result = watch.update(data,lanes:variant == "no lane" ? nil : mergeLanes,time:Double(i)*0.1)
        if i == 0 && !result.isEmpty { fatalError("unconfirmed user") }
    }
    return result
}
expect(walking("left").first?.crossing == true, "left crossing after track confirmation")
expect(walking("right").first?.crossing == true, "right crossing after track confirmation")
expect(walking("switch").first?.crossing == false, "category switch resets entry")
expect(walking("lost").isEmpty, "no ghost crossing on reappearance")
expect(walking("ambiguous").isEmpty, "overlapping tracks remain unconfirmed")
expect(walking("no lane").first?.crossing == false, "no crossing cue without lane geometry")
var userRoad = three
userRoad.users = walking("left")
expect(RoadSpace.project(userRoad, boxes: [], mount: mount)?.markers.count == 1, "project person independently of vehicles")
func stripeTrial(bend: Double = 0, broken: Bool = false, adjacent: Bool = false, masks: [CGRect] = []) -> [PaintTrace] {
    var frame = [UInt8](repeating: 40, count: 640*352*4)
    for row in 188...333 {
        let v = Double(row)/352
        let t = (v-0.54)/0.40
        if broken && ((0.26...0.36).contains(t) || (0.64...0.74).contains(t)) { continue }
        for i in -1...2 where adjacent || i == 0 || i == 1 {
            let x = lines.left.x(v)+Double(i)*lines.width(v)+bend*(t-0.5)*(t-0.5)
            let center = Int((640*x).rounded())
            for col in center-2...center+2 where (0..<640).contains(col) {
                for c in 0...2 { frame[(row*640+col)*4+c] = 232 }
            }
        }
    }
    return frame.withUnsafeBufferPointer { data in
        let p = Pixels(data: data.baseAddress!, stride: 2560, width: 640, height: 352)
        return (-1...2).compactMap { p.paintTrace($0, lanes: lines, masks: masks) }
    }
}
let striped = stripeTrial()
expect(striped.count == 2 && striped.allSatisfy { $0.style == .solid }, "continuous paint without invented neighbor")
let dashedPaint = stripeTrial(broken: true)
expect(dashedPaint.count == 2 && dashedPaint.allSatisfy { $0.style == .broken }, "two clean gaps mark dashed paint")
let neighbors = stripeTrial(adjacent: true)
expect(neighbors.count == 4, "detect two supported outer boundaries")
let curvedPaint = stripeTrial(bend: 0.08)
expect(curvedPaint.count == 2 && curvedPaint.allSatisfy { $0.bend > 0.05 }, "curved pair follows stripe samples")
expect(stripeTrial(bend: -0.08).first.map { $0.bend < -0.05 } == true, "opposite curve sign")
let hiddenPaint = stripeTrial(masks: [CGRect(x:0,y:0.6,width:1,height:0.25)])
expect(hiddenPaint.isEmpty, "occlusion cannot create a dashed road")
var paintTest = PaintMonitor()
expect(paintTest.update(curvedPaint).isEmpty, "one frame cannot confirm curve")
expect(paintTest.update(curvedPaint).count == 2, "confirm consistent bend")
expect(paintTest.update([]).isEmpty && paintTest.update(curvedPaint).isEmpty, "lost paint resets continuity")
var paintRoad = three
paintRoad.traces = neighbors
expect(RoadSpace.project(paintRoad, boxes: [], mount: mount)?.traces.count == 4, "3D trace projection")
func riskTest(_ ttc: Double?, sustained: Bool = true) -> [RiskNotice] {
    RiskNotice.ranked(alert: .near, traffic: "前车距离快速缩短", crossing: "疑似行人横穿",
                      kmh: 72, distance: 16, ttc: ttc, sustained: sustained)
}
let urgentNotice = riskTest(1.2)[0]
expect(urgentNotice.level == .urgent && urgentNotice.ttc == 1.2, "sustained rapid closure takes priority")
expect(riskTest(1.2, sustained: false)[0].title == "疑似行人横穿", "single short TTC cannot escalate")
expect(riskTest(.nan)[1].ttc == nil && riskTest(nil)[1].level == .warning, "invalid TTC suppressed")
expect(riskTest(2.5)[2].level == .warning && riskTest(2.5)[2].headway == 0.8, "short headway independent of TTC")
var voiceTest = RiskGate()
let riskWarning = riskTest(2.3)[1]
expect(voiceTest.maySpeak(riskWarning, at: 1, busy: false), "voice accepts initial warning")
expect(!voiceTest.maySpeak(riskWarning, at: 2, busy: false), "voice suppresses repeated message")
expect(voiceTest.maySpeak(urgentNotice, at: 2.1, busy: true), "escalation bypasses cooldown")
expect(!voiceTest.maySpeak(riskTest(2.5)[0], at: 2.2, busy: true), "no lower priority interruption")
expect(voiceTest.maySpeak(riskWarning, at: 11, busy: false), "voice resumes after quiet period")
expect(savedExample.events?.first(where: { $0.level == .urgent })?.ttc == 1.3, "timeline persists TTC")
var trendWatch = TrafficWatch()
var escalations = [Int]()
for i in 0...19 {
    let box = CGRect(x: 0.4, y: 0.5, width: 0.2, height: 0.14 + Double(i)*0.003)
    let state = RoadState(lanes: mergeLanes, vehicle: box, distance: Double(30-i), boxes: [box])
    if trendWatch.observe(state, speed: 72, at: Double(i)/10)?.sustained == true { escalations.append(i) }
}
expect(escalations.first == 18 || escalations.first == 19, "TTC escalation requires sustained tracking")
var riskMeter = TripMeter()
riskMeter.countRisk()
expect(riskMeter.summary(start: Date(), elapsed: 10).reminders == 1, "risk event counted in trip summary")
let hoodBox = CGRect(x: 0.006, y: 0.642, width: 0.884, height: 0.343)
let nearbyBox = CGRect(x: 0.1, y: 0.29, width: 0.8, height: 0.69)
expect(mount.probableHood(hoodBox) && !mount.probableHood(nearbyBox), "reject broad lower hood but retain tall close vehicle")
let faint = clear.map { $0 == 250 ? UInt8(78) : $0 }
func reviewed(_ bytes: [UInt8], bottom: Double) -> RoadState {
    var review = RoadTracker()
    return bytes.withUnsafeBufferPointer {
        let p = Pixels(data: $0.baseAddress!, stride: 2560, width: 640, height: 352)
        return review.analyze(p, objects: [], mount: Mount(reviewBottom: bottom), now: 0)
    }
}
expect(reviewed(faint, bottom: 0.76).lanes != nil, "faint paired markings above hood cutoff")
expect(reviewed([UInt8](repeating: 78, count: clear.count), bottom: 0.76).markings.isEmpty, "flat dim road has no markings")
var oneSide = faint
for row in 0..<352 {
    for x in 320..<640 { for c in 0...2 { oneSide[(row * 640 + x)*4+c] = 45 } }
}
let partialLane = reviewed(oneSide, bottom: 0.76)
expect(partialLane.markings.count == 1 && partialLane.lanes == nil && partialLane.distance == nil, "single marking cannot authorize range")
motion = VisualMotion()
let highRate = (0...16).map { estimate(texture(Double($0)*0.5), Double($0)/30) }
expect(close(highRate.last!, 54, tolerance: 4), "30 fps preserves motion baseline")
expect(estimate(texture(8.5), 17.0/30, lines: nil) == nil, "loss of lanes clears high-rate speed")
let shadow = Detection(rect: rect, kind: .truck, score: 0.76)
let boostSet = [shadow,shadow,lamp,Detection(rect: hoodBox, kind: .car, score: 0.85)]
expect(Decoder.additionalVehicles(boostSet, original: [], bottom: 0.94, mount: mount) == [rect], "shadow pass rejects hood, lamp and duplicate")
expect(Decoder.additionalVehicles(boostSet, original: [rect], bottom: 0.94, mount: mount).isEmpty, "shadow pass preserves original boxes")
expect(mount.matchesRoad(lines) && !Mount(height: 2.2).matchesRoad(lines), "reject inconsistent projected lane width")
expect(!Mount(horizon: 0.49).matchesRoad(lines), "reject horizon drift")
var odometry = ReviewTravel()
odometry.update(speed: 36, time: 0)
odometry.update(speed: 36, time: 0.2)
odometry.update(speed: nil, time: 0.3)
odometry.update(speed: 36, time: 0.4)
odometry.update(speed: 36, time: 1)
expect(close(odometry.metres, 2), "integrate only contiguous measured intervals")
let weakPaint = clear.map { $0 == 250 ? UInt8(63) : $0 }
expect(reviewed(weakPaint, bottom: 0.76).lanes != nil, "learned scanline mask recovers low contrast paint")
var horizonVotes = ReviewHorizon()
let repeated = (0..<12).map { horizonVotes.observe([lines, lines], time: Double($0)/30) }
expect(repeated[10] == nil && close(repeated[11], 0.46), "one horizon vote per frame with multiple seeds")
expect(horizonVotes.observe([lines], time: 2) == nil, "seek resets replay horizon votes")
var scattered = ReviewHorizon()
for i in 0..<11 { _ = scattered.observe([], time: Double(i)/30) }
expect(scattered.observe(Array(repeating: lines, count: 30), time: 0.4) == nil, "single frame cannot establish horizon")
func rowCheck(_ xs: [Int], limit: Double) -> CGRect? {
    var bytes = [UInt8](repeating: 30, count: 640*352*4)
    for x in xs {
        for y in 198...201 {
            for col in x...x+4 { for c in 0...2 { bytes[(y*640+col)*4+c] = 230 } }
        }
    }
    return bytes.withUnsafeBufferPointer {
        Pixels(data: $0.baseAddress!, stride: 2560, width: 640, height: 352).lightRow(bottom: limit)
    }
}
expect(rowCheck([340,360,395,455],limit: 0.76) != nil, "aligned side lights visible above hood")
expect(rowCheck([340,360,395],limit: 0.76) == nil, "three points do not form a row")
expect(rowCheck([340,360,395,455],limit: 0.55) == nil, "ignore lights below cutoff")
expect(Mount(detailedReview: true).modelName == "RoadObjects", "replay preference cannot enable live M")
expect(Mount(detailedReview: true, reviewBottom: 0.76).modelName == "RoadReview", "enhanced replay uses M")
expect(Mount(reviewBottom: 0.76).modelName == "RoadObjects", "lightweight replay uses Tiny")
expect(LiveVision.current(0, at: 0.54) && !LiveVision.current(0, at: 0.55) && !LiveVision.current(1, at: 0), "reject expired or future camera readings")
var dimLive = RoadState(condition: .dim, lanes: lines, vehicle: rect, distance: 10, lamp: .red, visualSpeed: 60)
let gated = LiveVision.validated(dimLive, mount: mount)
expect(gated.distance == nil && gated.visualSpeed == nil && gated.vehicle == nil && gated.lamp == nil, "dark live frame suppresses estimates and signals")
expect(LiveVision.validated(dimLive, mount: Mount(calibrated: true, reviewBottom: 0.76)).distance == 10, "replay keeps separate inspection mode")
dimLive.condition = .normal
expect(LiveVision.validated(dimLive, mount: mount).distance == 10, "matched pose keeps fresh observations")
expect(LiveVision.validated(dimLive, mount: Mount(height: 2.3, calibrated: true)).distance == nil, "live pose mismatch clears range")
dimLive.hasModel = false
expect(LiveVision.validated(dimLive, mount: mount).distance == nil, "model failure removes live distance")
var leadWindow = LeadWindow()
func sampleLead(_ t: Double, _ target: CGRect = aBox, _ gap: Double = 20, others: [CGRect] = []) -> Double? {
    leadWindow.observe(boxes: [target] + others, target: target, gap: gap, time: t)
}
expect(sampleLead(0) == nil && sampleLead(0.1) == nil && sampleLead(0.2) == 20, "confirm three consecutive lead observations")
let shiftedLead = aBox.offsetBy(dx: 0.11, dy: 0)
expect(sampleLead(0.3, shiftedLead) == nil && leadWindow.count == 1, "overlapping replacement cannot inherit old median")
expect(sampleLead(0.4, shiftedLead) == nil && sampleLead(0.5, shiftedLead) == 20, "replacement needs independent confirmation")
expect(sampleLead(1.1, shiftedLead) == nil && leadWindow.count == 1, "late lead resets the median")
expect(sampleLead(1.14, shiftedLead, 16) == nil && leadWindow.count == 1, "implausibly fast distance change restarts confirmation")
expect(sampleLead(1.2, shiftedLead, others: [shiftedLead]) == nil && leadWindow.count == 0, "duplicate detections cannot establish a unique lead")
_ = sampleLead(2)
_ = sampleLead(2.1)
expect(sampleLead(2.2, aBox.offsetBy(dx: 0.04,dy: 0), others: [aBox.offsetBy(dx: -0.04,dy: 0)]) == nil && leadWindow.count == 1, "ambiguous split starts fresh history")
let brokenTrend = RoadState(lanes: mergeLanes, vehicle: trendWatchBox(), distance: 21, boxes: [trendWatchBox()])
func trendWatchBox() -> CGRect { CGRect(x: 0.4, y: 0.5, width: 0.2, height: 0.197) }
expect(trendWatch.observe(brokenTrend, speed: 72, at: 2) == nil, "drop held closing warning immediately when range trend breaks")
var stripeTest = StripeSearch()
func scanPaint(_ image: [UInt8], state: RoadState, at time: Double) -> [StripeFragment] {
    image.withUnsafeBufferPointer {
        let pixels = Pixels(data: $0.baseAddress!, stride: 2560, width: 640, height: 352)
        return stripeTest.observe(pixels, state: state, mount: Mount(calibrated: true, reviewBottom: 0.76), time: time)
    }
}
var shortPaint = [UInt8](repeating: 45, count: clear.count)
shortPaint.replaceSubrange(212*2560..<228*2560, with: clear[212*2560..<228*2560])
expect(scanPaint(shortPaint, state: RoadState(), at: 0).isEmpty, "short marks require recent full geometry")
_ = scanPaint(clear, state: RoadState(lanes: lines), at: 0.1)
let pieces = scanPaint(shortPaint, state: RoadState(), at: 0.15)
expect(pieces.count == 2 && pieces.allSatisfy { $0.start.y >= 212.0/352 && $0.end.y <= 227.0/352 }, "short marks stop at measured endpoints")
expect(scanPaint(shortPaint, state: RoadState(boxes: [CGRect(x: 0,y: 0,width: 1,height: 1)]), at: 0.2).isEmpty, "short marks respect vehicle masks")
expect(scanPaint([UInt8](repeating: 45, count: clear.count), state: RoadState(), at: 0.25).isEmpty, "never draw old lines on blank footage")
expect(scanPaint(shortPaint, state: RoadState(), at: 0.36).isEmpty, "partial detections cannot extend the search window")
let deltaNear = mount.rangeSensitivity(bottom: 0.65) ?? 99
let deltaFar = mount.rangeSensitivity(bottom: 0.50) ?? 0
expect(deltaFar > deltaNear && deltaNear > 0, "ground projection more sensitive at long range")
expect(mount.rangeSensitivity(bottom: 0.461) == nil && Mount().rangeSensitivity(bottom: 0.65) == nil, "reject singular or uncalibrated perturbations")
let inspectMount = Mount(inspectContinuity: true, detailedReview: true, reviewBottom: 0.76)
let largeBox = CGRect(x: 0.52, y: 0.15, width: 0.34, height: 0.51)
let strongTruck = Detection(rect: largeBox, kind: .truck, score: 0.72)
let weakBus = Detection(rect: largeBox, kind: .bus, score: 0.29)
var evidence = ReviewContinuity()
func inspect(_ hits: [Detection], _ t: Double, _ camera: Mount = inspectMount) -> [CGRect] {
    evidence.update(hits, mount: camera, bottom: 0.76, time: t)
}
expect(inspect([weakBus], 0).isEmpty, "weak detection alone cannot start review evidence")
_ = inspect([strongTruck], 0.03)
expect(inspect([weakBus], 0.06).isEmpty, "one strong detection insufficient")
_ = inspect([strongTruck], 0.09)
_ = inspect([strongTruck], 0.12)
expect(inspect([weakBus], 0.15) == [largeBox], "match current large vehicle candidate after two strong hits")
expect(inspect([], 0.18).isEmpty, "never extrapolate a box over an empty frame")
expect(inspect([weakBus], 0.21) == [largeBox], "allow current evidence following a brief gap")
for i in 8...17 { _ = inspect([weakBus], Double(i)*0.03) }
expect(inspect([weakBus], 0.54).isEmpty, "weak evidence cannot extend the confirmation lifetime")
_ = inspect([strongTruck], 1)
_ = inspect([strongTruck], 1.04)
expect(inspect([weakBus,weakBus], 1.08).isEmpty, "reject ambiguous overlap")
_ = inspect([strongTruck], 2)
_ = inspect([strongTruck], 2.04)
expect(inspect([weakBus], 2.08, Mount()).isEmpty, "live mode cannot emit weak review candidates")
let lowRow = [1.28,0.69,2.45,1.32,0.0,0.0,0.29,0.0]
func weakValue(_ row: Int, _ col: Int) -> Double { row == 3709 ? lowRow[col] : 0 }
expect(Decoder.decode(weakValue).isEmpty && Decoder.reviewDetections(weakValue).count == 1, "inspection does not change normal decoding threshold")
let translated = LiveVision.captureTime(pts: 1100, sessionNow: 1100.40, uptime: 20)
expect(close(translated, 19.6), "translate capture latency across clock epochs")
expect(!LiveVision.current(translated ?? 0, at: 20.16), "queue and inference latency share one budget")
expect(LiveVision.captureTime(pts: 10, sessionNow: 10.6, uptime: 99) == nil, "discard already expired sample")
expect(LiveVision.captureTime(pts: 10, sessionNow: 9, uptime: 99) == nil && LiveVision.captureTime(pts: .nan, sessionNow: 10, uptime: 99) == nil, "reject invalid session times")
var durations = VisionMeter()
durations.observe(three, captured: 0, received: 0.1)
durations.observe(RoadState(lanes: lines), captured: 0.2, received: 0.3)
durations.observe(RoadState(condition: .dim), captured: 0.35, received: 0.4)
durations.observe(RoadState(), captured: 1, received: 1.2)
let summaryVision = durations.summary(at: 10)
expect(close(summaryVision.available, 0.65) && close(summaryVision.lanes, 0.3) && close(summaryVision.range, 0.2), "no overlapping, dim, delayed or stale coverage")
expect(durations.summary(at: 10) == summaryVision, "summary does not double-count held readings")
var recordedVision = trip
recordedVision.vision = summaryVision
let decodedVision = try! JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(recordedVision))
expect(decodedVision.vision == summaryVision && Trip.csv([recordedVision]).contains(",0.65,0.30,0.20"), "history and CSV retain vision times")
let legacyVisionTrip = try! JSONDecoder().decode(Trip.self, from: JSONEncoder().encode(trip))
expect(legacyVisionTrip.vision == nil && Trip.csv([legacyVisionTrip]).contains(",,,\r\n"), "absent coverage is unknown on old trips")
expect(Driving.speed(mps: 18, accuracy: 2, age: 1.6) != nil, "current GPS boundary is accepted")
expect(Driving.speed(mps: 18, accuracy: 2, age: 1.61) == nil, "stale GPS is rejected before display")

do {
    let liveM = Mount(calibrated: true, enhancedLive: true)
    expect(liveM.modelName == "RoadReview", "opt-in live M")
    expect(Mount(enhancedLive: true).modelName == "RoadObjects", "alignment uses Tiny")
    expect(Mount(calibrated: true, enhancedLive: true, reviewBottom: 0.76).modelName == "RoadObjects", "live preference isolated from replay")
    var budget = LiveModelBudget()
    budget.record(age: 1, failed: false)
    budget.record(age: 0.45, failed: false)
    budget.record(age: 0.1, failed: false)
    budget.record(age: 0.45, failed: false)
    expect(!budget.downgraded, "ignore cold load and isolated latency")
    budget.record(age: 0.45, failed: false)
    expect(budget.select(liveM, heat: 0, lowPower: false).modelName == "RoadObjects", "persistent latency drops M")
    for heat in [0, 2] {
        budget = LiveModelBudget()
        _ = budget.select(liveM, heat: heat, lowPower: heat == 0)
        expect(!budget.select(liveM, heat: 0, lowPower: false).enhancedLive, "power or heat fallback sticks")
    }
    budget = LiveModelBudget()
    budget.record(age: 0.1, failed: true)
    expect(budget.downgraded, "failed inference falls back immediately")
}
do {
    var history = ReplayPaintHistory()
    let left = Boundary(slope: -0.7, intercept: 0.822)
    let right = Boundary(slope: 0.7, intercept: 0.178)
    let edge = Boundary(slope: 1.2, intercept: -0.052)
    let clean = Lanes(left: left, right: right)
    let passing = Lanes(left: left, right: edge)
    let initial = history.select([clean], singles: [], now: 1) { _ in [] }
    expect(initial.count == 2, "replay accepts an initial pair")
    let one = history.select([passing], singles: [], now: 1.05) { _ in [] }
    expect(one.count == 1 && one.first?.slope == left.slope, "reject displaced truck edge while keeping left paint")
    let empty = history.select([], singles: [], now: 1.1) { _ in [] }
    expect(empty.isEmpty, "history never paints a missing line")
    let recovered = history.select([passing], singles: [], now: 1.15) { _ in [right] }
    expect(recovered.count == 2 && recovered.last?.slope == right.slope, "rescan must supply current right paint")
    let changed = history.select([passing], singles: [], now: 1.6) { _ in [] }
    expect(changed.count == 2, "expired history allows new road geometry")
}
do {
    var evidence = HoodEvidence()
    func sample(_ t: Double, step: Bool = true) -> Double? {
        var bytes = [UInt8](repeating: 85, count: 640*352*4)
        if step { bytes.replaceSubrange((270*2560)..<bytes.count, with: repeatElement(UInt8(40), count: 82*2560)) }
        return bytes.withUnsafeBufferPointer {
            evidence.observe(Pixels(data: $0.baseAddress!, stride: 2560, width: 640, height: 352), at: t)
        }
    }
    let lower = Detection(rect: CGRect(x: 0.005, y: 0.572, width: 0.77, height: 0.413), kind: .car, score: 0.54)
    expect(sample(0) == nil && sample(0.1) == nil, "one or two frames cannot confirm a hood seam")
    let seam = sample(0.2)
    expect(HoodEvidence.rejects(lower, edge: seam), "stationary seam confirms a wide low edge box")
    expect(!HoodEvidence.rejects(lower, edge: nil), "ambiguous box retained without seam")
    expect(!HoodEvidence.rejects(Detection(rect: lower.rect, kind: .car, score: 0.9), edge: seam), "retain confident close car")
    expect(!HoodEvidence.rejects(Detection(rect: nearbyBox, kind: .truck, score: 0.52), edge: seam), "retain tall truck despite seam")
    expect(!HoodEvidence.rejects(Detection(rect: CGRect(x: 0.54, y: 0.03, width: 0.45, height: 0.95), kind: .truck, score: 0.5), edge: seam), "keep passing truck at image edge")
    expect(sample(0.6) == nil && sample(0.7) == nil && sample(0.8) != nil, "gap requires three new seam observations")
    expect(sample(0.3) == nil, "seek discards old hood evidence")
    expect(sample(0.4, step: false) == nil && sample(0.5) == nil && sample(0.6) == nil, "flat road breaks seam sequence")
}
do {
    let low = Detection(rect: CGRect(x: 0.005, y: 0.572, width: 0.77, height: 0.413), kind: .car, score: 0.54)
    let interior = Detection(rect: CGRect(x: 0.018, y: 0.572, width: 0.77, height: 0.4), kind: .car, score: 0.54)
    expect(HoodEvidence.rejects(interior, edge: 0.77) && !HoodEvidence.rejectsLive(interior, edge: 0.77), "live preserves boxes inside ranging borders")
    var tracker = RoadTracker()
    var scene = road(withLamp: false)
    for i in scene.indices where scene[i] == 45 && i < 270*2560 { scene[i] = 85 }
    func sample(_ time: Double, _ config: Mount = mount, _ list: [Detection]? = [low]) -> RoadState {
        scene.withUnsafeBufferPointer {
            tracker.analyze(Pixels(data: $0.baseAddress!, stride: 2560, width: 640, height: 352),
                            objects: list, mount: config, now: time)
        }
    }
    expect(sample(0).boxes.count == 1 && sample(0.1).boxes.count == 1, "live waits for seam confirmation")
    let filtered = sample(0.2)
    expect(filtered.boxes.isEmpty && (0.74...0.79).contains(filtered.visibleBottom), "confirmed live hood limits the visible road")
    expect(filtered.lanes != nil && filtered.distance == nil, "recover paint above seam without creating lead distance")
    expect(sample(0.3, mount, [interior]).boxes == [interior.rect], "live keeps eligible vehicle near seam")
    _ = sample(0.4, mount, nil)
    expect(sample(0.5).boxes.count == 1, "missing prediction clears live seam")
    _ = sample(0.6)
    expect(sample(0.7, Mount(calibrated: true, enhancedLive: true)).boxes.count == 1, "changed camera configuration resets seam")
    tracker = RoadTracker()
    for i in 1...3 { _ = sample(Double(i)/10, Mount()) }
    expect(sample(0.4, Mount()).boxes.count == 1, "alignment never applies live rejection")
}
do {
    func lateralTrial(_ positions: [Double], split: Bool = false, pan: Bool = false) -> String? {
        var watch = ReplayLateralWatch()
        var result: String?
        for (i,p) in positions.enumerated() {
            let y = 0.64, width = lines.width(y)
            let shift = pan ? (p-0.5)*width : 0
            let moved = Lanes(left: Boundary(slope: lines.left.slope, intercept: lines.left.intercept+shift),
                              right: Boundary(slope: lines.right.slope, intercept: lines.right.intercept+shift))
            let box = CGRect(x: lines.left.x(y) + p*width - 0.04, y: y-0.09, width: 0.08, height: 0.09)
            let id = split && i >= 3 ? 2 : 1
            let cues = watch.update([TrackedCar(id:id,rect:box)], lanes:moved, time:Double(i)/10)
            result = result ?? cues[id]
        }
        return result
    }
    let leftward = [0.5,0.47,0.35,0.24,0.14,0.06,-0.04]
    expect(lateralTrial(leftward) == "疑似前车左移", "replay front car moves left")
    expect(lateralTrial(leftward.map { 1-$0 }) == "疑似前车右移", "replay front car moves right")
    expect(lateralTrial(leftward, split:true) == nil, "replay does not join separate IDs")
    expect(lateralTrial(leftward, pan:true) == nil, "shared camera and lane movement is not lateral motion")
    expect(lateralTrial([0.5,0.48,0.52,0.5,0.12,0.1]) == nil, "abrupt reassociation cannot trigger lateral cue")
    var paired = [UInt8](repeating: 50, count: 640*352*4)
    for y in 176...269 {
        let v = Double(y)/352
        let u = (v - 0.63)/0.26
        let x = Int((lines.left.x(v) + 0.052*u*u)*640)
        for center in [x-12,x] {
            for col in center-2...center+2 {
                for c in 0...2 { paired[(640*y+col)*4+c] = 240 }
            }
        }
    }
    paired.withUnsafeBufferPointer {
        let frame = Pixels(data:$0.baseAddress!,stride:2560,width:640,height:352)
        let trace = frame.paintTrace(0,lanes:lines,masks:[],reviewBottom:0.76)
        expect((trace?.bend ?? 0) > 0.025 && (trace?.points.last?.y ?? 1) <= 0.76, "review follows curved paired paint and respects hood")
        expect(frame.paintTrace(0,lanes:lines,masks:[CGRect(x:0,y:0,width:1,height:1)],reviewBottom:0.76) == nil, "never fit across fully occluded paint")
        let single = RoadState(markings:[lines.left],visibleBottom:0.76)
        let oneTrace = frame.reviewTraces(single,masks:[])
        expect(oneTrace.count == 1 && oneTrace.first?.index == 0 && (oneTrace.first?.bend ?? 0) > 0.025, "fit a curved left marking without a right boundary")
        expect(frame.reviewTraces(RoadState(),masks:[]).isEmpty, "missing markings cannot create a curve")
        expect(frame.reviewTraces(single,masks:[CGRect(x:0,y:0,width:1,height:1)]).isEmpty, "occluded single marking has no trace")
        expect(frame.reviewTraces(RoadState(markings:[lines.left],visibleBottom:0.55),masks:[]).isEmpty, "short visible road cannot support single curve")
    }
}
do {
    var straight = [UInt8](repeating: 55, count: 640*352*4)
    for y in 176...269 where y % 15 < 11 {
        let x = Int((lines.right.x(Double(y)/352)*640).rounded())
        for center in [x,x+12] {
            for col in center-2...center+2 {
                for c in 0...2 { straight[(640*y+col)*4+c] = 240 }
            }
        }
    }
    straight.withUnsafeBufferPointer {
        let frame = Pixels(data:$0.baseAddress!,stride:2560,width:640,height:352)
        let traces = frame.reviewTraces(RoadState(markings:[lines.right],visibleBottom:0.76),masks:[])
        expect(traces.count == 1 && traces.first?.index == 1, "right-only dashed marking stays on right")
        expect(abs(traces.first?.bend ?? 1) < 0.01, "straight paired dashes stay straight")
        expect(traces.first?.points.allSatisfy { abs($0.x-lines.right.x($0.y)) < 0.005 } == true, "trace follows inner paint stripe")
    }
}
do {
    let clean = RoadRibbon(RoadState(lanes:lines,visibleBottom:0.74))
    expect(clean.fill.count == 50 && clean.fill.allSatisfy { $0.y <= 0.74 }, "cockpit fill ends at the visible road")
    let a = PaintTrace(index:0,style:.solid,points:[CGPoint(x:0.45,y:0.53),CGPoint(x:0.34,y:0.7)],bend:0)
    let b = PaintTrace(index:1,style:.solid,points:[CGPoint(x:0.58,y:0.58),CGPoint(x:0.68,y:0.77)],bend:0)
    let overlap = RoadRibbon(RoadState(lanes:lines,traces:[a,b]))
    expect(overlap.fill.count == 50 && overlap.fill.allSatisfy { (0.58...0.7).contains($0.y) }, "ribbon uses only shared measured span")
    expect(RoadRibbon(RoadState(traces:[a])).fill.isEmpty, "single marking does not imply a lane")
    expect(RoadRibbon(RoadState(condition:.dim,lanes:lines)).fill.isEmpty, "no dim road fill")
    expect(RoadRibbon(RoadState(lanes:lines,poseMismatch:true)).fill.isEmpty, "misaligned geometry has no road fill")
    let crossed = PaintTrace(index:1,style:.solid,points:a.points,bend:0)
    expect(RoadRibbon(RoadState(lanes:lines,traces:[a,crossed])).fill.isEmpty, "overlapping traces cannot create a corridor")
}
do {
    let target = EventReview(mark:ReviewMark(time:39.5666666667,title:"疑似前车左移"))
    expect(abs(target.start-37.5666666667) < 0.00001, "event review warms up two seconds of tracking")
    expect(!target.reached(39.54) && target.reached(1187.0/30), "event review stops at recorded PTS with rounding tolerance")
    expect(target.reached(39.6) && !target.reached(.nan), "event review handles a skipped timestamp")
    expect(target.progress(20) == 0 && target.progress(45) == 1, "event progress stays in bounds")
    let early = EventReview(mark:ReviewMark(time:0.2,title:"疑似行人"))
    expect(early.start == 0 && early.progress(0.1) == 0.5, "early events start at the video beginning")
    let first = EventReview(mark:ReviewMark(time:0,title:"首帧"))
    expect(first.reached(0) && first.progress(0).isFinite, "first frame event needs no warm up")
}
do {
    var loop = ReviewLoop()
    expect(!loop.setEnd(9) && !loop.active, "B requires A")
    loop.setStart(.nan)
    expect(loop.first == nil, "nonfinite start rejected")
    loop.setStart(37.5)
    loop.seek(39.56)
    expect(loop.first == 37.5 && !loop.active, "scrubbing preserves pending start")
    expect(!loop.setEnd(37.5) && !loop.setEnd(35), "empty or reversed loop rejected")
    expect(loop.setEnd(39.5666666667) && loop.active, "forward interval activates loop")
    expect(!loop.atEnd(39.53) && loop.atEnd(1187.0/30), "loop ends at the B presentation timestamp")
    loop.seek(38)
    expect(loop.active, "scrubbing inside loop preserves it")
    loop.seek(40)
    expect(!loop.active && loop.first == nil, "scrubbing outside exits loop")
    loop.setStart(0)
    _ = loop.setEnd(1)
    loop.setStart(0.1)
    expect(loop.first == 0.1 && loop.last == nil, "new A clears stale B")
}
do {
    let box = CGRect(x:0.42,y:0.51,width:0.10,height:0.10)
    func bridge(_ gaps: Int, returnAt: Double, candidates: [CGRect], valid: Bool = true) -> [TrackedCar] {
        var tracks = ReplayCarTracker()
        _ = tracks.update([box],at:0,usable:true)
        _ = tracks.update([box],at:0.03,usable:true)
        for i in 1...gaps {
            let hidden = tracks.update([],at:Double(i+1)*0.03,usable:valid)
            precondition(hidden.isEmpty)
        }
        return tracks.update(candidates,at:returnAt,usable:true)
    }
    expect(bridge(1, returnAt:0.09,candidates:[box]).first?.id == 1, "replay links a single missed frame")
    expect(bridge(2, returnAt:0.12,candidates:[box]).first?.id == 1, "replay links two missed frames")
    expect(bridge(3, returnAt:0.15,candidates:[box]).first?.id != 1, "third missing frame expires replay link")
    expect(bridge(1, returnAt:0.20,candidates:[box]).first?.id != 1, "elapsed time also limits replay links")
    expect(bridge(1, returnAt:0.09,candidates:[box],valid:false).first?.id != 1, "bad frame cancels replay bridge")
    expect(bridge(1, returnAt:0.09,candidates:[box,box]).allSatisfy { $0.id != 1 }, "ambiguous nearby cars cannot inherit a missing ID")
    expect(bridge(1, returnAt:0.09,candidates:[box.offsetBy(dx:0.12,dy:0)]).first?.id != 1, "unrelated vehicle starts another track")
    var live = CarTracker()
    _ = live.update([box],at:0)
    _ = live.update([box],at:0.03)
    _ = live.update([],at:0.06)
    expect(live.update([box],at:0.09).first?.id != 1, "live IDs never bridge detection gaps")
    var replay = ReplayCarTracker()
    var watch = ReplayLateralWatch()
    var cue = false
    for i in 0...12 {
        let time = Double(i)/30
        let width = lines.width(0.64)
        let x = lines.left.x(0.64) + width*(0.5-0.04*Double(i))
        let current = CGRect(x:x-0.04,y:0.55,width:0.08,height:0.09)
        let cars = replay.update((7...8).contains(i) ? [] : [current],at:time,usable:true)
        let events = watch.update(cars,lanes:lines,time:time,missing:replay.missing)
        if i == 8 { expect(cars.isEmpty && events.isEmpty && replay.missing == [1], "absent car has no synthetic box or cue") }
        if events[1] == "疑似前车左移" { cue = true }
    }
    expect(cue, "motion history resumes after unique observed car returns")
}
do {
    func recovery(_ dx: Double, _ dy: Double) -> Int? {
        var track = ReplayCarTracker()
        let b = CGRect(x:0.41,y:0.44,width:0.1,height:0.1)
        _ = track.update([b.offsetBy(dx:-0.006,dy:-0.006)],at:0,usable:true)
        _ = track.update([b],at:0.04,usable:true)
        _ = track.update([],at:0.08,usable:true)
        return track.update([b.offsetBy(dx:dx,dy:dy)],at:0.12,usable:true).first?.id
    }
    expect(recovery(0.012,0.012) == 1, "consistent motion can resume an observed ID")
    expect(recovery(-0.005,0.012) != 1, "opposite horizontal motion cannot take over ID")
    expect(recovery(0.012,-0.005) != 1, "opposite vertical motion cannot take over ID")
}
do {
    func laneGapTrial(_ absent: Set<Int>, allow: Bool) -> [Int] {
        var watch = ReplayLateralWatch(), cues = [Int]()
        for (i,x) in [0.50,0.48,0.42,0.37,0.31,0.26,0.20,0.14,0.10,0.21,0.34].enumerated() {
            let b = CGRect(x:lines.left.x(0.64)+x*lines.width(0.64)-0.04,y:0.55,width:0.08,height:0.09)
            let car = TrackedCar(id:1,rect:b)
            if watch.update([car],lanes:absent.contains(i) ? nil : lines,time:Double(i)/20,allowLineGap:allow)[1] != nil { cues.append(i) }
        }
        return cues
    }
    expect(laneGapTrial([4],allow:true) == [8,9], "one lost lane frame can recover without prolonging a returned car cue")
    expect(laneGapTrial([4,5],allow:true).isEmpty, "two missing lane frames discard lateral evidence")
    expect(laneGapTrial([4],allow:false).isEmpty, "bad image quality invalidates lateral evidence immediately")
    expect(laneGapTrial([8],allow:true) == [], "missing geometry cannot issue a movement event")
}
do {
    var image = [UInt8](repeating:45,count:640*352*4)
    for row in 178...263 {
        let y = Double(row)/352
        let shift = 0.05 * pow((y-0.63)/0.26,2)
        for side in [lines.left,lines.right] {
            let center = Int((side.x(y)+shift)*640)
            for x in center-2...center+2 { for c in 0...2 { image[4*(row*640+x)+c] = 240 } }
        }
    }
    image.withUnsafeBufferPointer {
        let frame = Pixels(data:$0.baseAddress!,stride:2560,width:640,height:352)
        let hits = frame.liveTraces(lanes:lines,masks:[],bottom:0.76)
        expect(frame.paintTrace(0,lanes:lines,masks:[]) == nil && hits.count == 2, "dense live display recovers short visible curved paint")
        var monitor = PaintMonitor()
        expect(monitor.update(hits).isEmpty && monitor.update(hits).count == 2, "live fallback still needs consecutive support")
        expect(frame.liveTraces(lanes:lines,masks:[CGRect(x:0,y:0,width:1,height:1)],bottom:0.76).isEmpty, "masked live paint cannot produce a fallback")
    }
}
do {
    var voter = ReviewHorizon()
    var fit = LaneCalibration()
    var result: MountSuggestion?
    func laneAt(_ h: Double) -> Lanes {
        Lanes(left:Boundary(slope:-0.7,intercept:0.5+0.7*h), right:Boundary(slope:0.7,intercept:0.5-0.7*h))
    }
    for i in 0..<12 {
        let time = Double(i)/10
        let vote = voter.observe([laneAt(0.46),laneAt(0.52)],time:time)
        if i == 11 { expect(vote == nil, "equally supported horizon clusters cannot be resolved by seed order") }
        result = fit.observe(laneAt(0.46+Double(i)*0.001),mount:mount,at:time)
    }
    expect(result == nil,"slow pitch drift prevents calibration even within total spread")
    for i in 12..<24 { result = fit.observe(laneAt(0.471),mount:mount,at:Double(i)/10) }
    expect(close(result?.horizon,0.471), "stable pitch can recover a camera fit")
    expect(fit.observe(lines,mount:mount,at:.nan) == nil && fit.observe(lines,mount:mount,at:2.4) == nil, "invalid time resets calibration")
}
func recentTrend(_ slope: Double) -> Approach? {
    var history = RangeHistory(), result: Approach?
    for i in 0...31 {
        let t = Double(i)/20
        let d = 18 - 2.1 * min(t,1.2) - slope * max(0,t-1.2)
        result = history.observe(id: 1, distance: d, at: t, stationary: false)
    }
    return result
}
expect(recentTrend(2.1)?.ttc != nil, "steady approach retains TTC")
expect(recentTrend(0) == nil, "flat recent range suppresses stale closing speed")
expect(recentTrend(-0.3) == nil, "receding recent range suppresses stale TTC")
func lateralTrial(_ right: Bool, _ gap: Int? = nil, speed: Double? = 30) -> String? {
    var watch = LiveLateralWatch(), road = RoadState(), title: String?
    for (i,x) in [0.50,0.48,0.42,0.37,0.31,0.26,0.20,0.14,0.10].enumerated() {
        road.lanes = i == gap ? nil : lines
        road.boxes = [CGRect(x: lines.left.x(0.64)+(right ? 1-x : x)*lines.width(0.64)-0.04,y:0.55,width:0.08,height:0.09)]
        title = watch.update(road,speed:speed,time:Double(i)/15).first?.1
    }
    return title
}
expect(lateralTrial(false) == "疑似前车左移", "live visual left shift")
expect(lateralTrial(true) == "疑似前车右移", "live visual right shift")
expect(lateralTrial(true,4) == nil, "live lane gap clears shift evidence")
expect(lateralTrial(false,speed:nil) == nil && lateralTrial(false,speed:14) == nil, "invalid or low speed hides shift")
do {
    var monitor = PaintMonitor()
    func stripe(_ shift: Double) -> PaintTrace {
        let points = (0...20).map { i -> CGPoint in
            let t = Double(i)/20
            return CGPoint(x:0.42-0.16*t+0.025*t*t+shift*(1-t),y:0.50+0.20*t)
        }
        return PaintTrace(index:0,style:.uncertain,points:points,bend:0.025)
    }
    _ = monitor.update([stripe(0)])
    expect(monitor.single == nil, "isolated paint needs two frames")
    let pair = monitor.update([stripe(0.005)])
    expect(pair.isEmpty && monitor.single?.index == 0, "single paint remains outside paired road geometry")
    var road = RoadState()
    road.lanes = lines
    road.singlePaint = monitor.single
    road.visibleBottom = 0.65
    let ribbon = RoadRibbon(road)
    expect(!ribbon.left.isEmpty && ribbon.left.allSatisfy { $0.y <= 0.65 } && ribbon.right.isEmpty && ribbon.fill.isEmpty, "single paint clips at hood without invented opposite line or fill")
    _ = monitor.update([stripe(0.05)])
    expect(monitor.single == nil, "matching endpoint cannot hide a diverging line")
    _ = monitor.update([stripe(0.05)])
    _ = monitor.update([])
    expect(monitor.single == nil, "single paint disappears on loss")
}
do {
    func band(_ depth: Int) -> Double? {
        var bytes = [UInt8](repeating: 85, count: 640*352*4)
        bytes.replaceSubrange(270*2560..<(270+depth)*2560, with: repeatElement(UInt8(35), count: depth*2560))
        var evidence = HoodEvidence()
        return bytes.withUnsafeBufferPointer {
            let frame = Pixels(data: $0.baseAddress!,stride:2560,width:640,height:352)
            _ = evidence.observe(frame, at:0)
            _ = evidence.observe(frame, at:0.1)
            return evidence.observe(frame, at:0.2)
        }
    }
    expect(band(7) == nil, "narrow shadow is not a hood seam")
    expect(band(80) != nil, "deep dark hood remains supported")
}
do {
    let large = CGRect(x:0.3,y:0.4,width:0.3,height:0.25)
    let small = CGRect(x:0.4,y:0.5,width:0.08,height:0.06)
    let weak = Detection(rect:small,kind:.car,score:0.65)
    let strong = Detection(rect:large,kind:.truck,score:0.85)
    expect(Decoder.additionalVehicles([weak,strong],original:[],bottom:0.94,mount:mount) == [large],"night nesting keeps stronger proposal")
    expect(Decoder.additionalVehicles([strong],original:[small],bottom:0.94,mount:mount).isEmpty,"night proposal cannot replace original")
    expect(!Decoder.overlapsVehicle(large,small.offsetBy(dx:0.18,dy:0)),"adjacent partial overlap remains separate")
}
do {
    func mergeWobble(_ path: [Double]) -> Bool {
        var watch = EntryWatch()
        for (i,p) in path.enumerated() {
            let b = CGRect(x:0.28+p*0.30,y:0.60,width:0.14,height:0.16)
            if !watch.update([TrackedCar(id:1,rect:b)],lanes:mergeLanes,time:Double(i)/10).isEmpty { return true }
        }
        return false
    }
    expect(!mergeWobble([-0.22,-0.14,0.02,-0.10,0.09,0.19]),"reversing track does not announce cut-in")
    expect(mergeWobble([-0.22,-0.14,0.02,-0.01,0.09,0.19]),"minor jitter retains cut-in")
}
do {
    func heldEntry(_ end: Double, mismatch: Bool = false) -> Bool {
        var watch = TrafficWatch(), cue: TrafficCue?
        for (i,p) in [-0.22,-0.14,-0.06,0.02,0.11,0.19,end].enumerated() {
            let b = CGRect(x:0.28+p*0.30,y:0.60,width:0.14,height:0.16)
            var road = RoadState(lanes:mergeLanes,boxes:[b])
            road.poseMismatch = mismatch && i == 6
            cue = watch.observe(road,speed:45,at:Double(i)/10)
        }
        return cue != nil
    }
    expect(heldEntry(0.22),"held entry still inside lane")
    expect(!heldEntry(-0.01),"exit cancels entry during hold")
    expect(!heldEntry(0.22,mismatch:true),"invalid pose clears held entry")
}
do {
    func noisyStop(_ lastDrop: Double) -> Approach? {
        var history = RangeHistory(), trend: Approach?
        for i in 0...31 {
            let t = Double(i)/20
            let d = 18 - 2.1*min(t,1.2) - (i == 31 ? lastDrop : 0)
            trend = history.observe(id:8,distance:d,at:t,stationary:false)
        }
        return trend
    }
    expect(noisyStop(0.18) == nil,"one short range outlier cannot revive old TTC")
    expect(recentTrend(2.4)?.ttc != nil,"multiple samples confirm sustained approach")
}
do {
    func segment(_ rows: [Double]) -> PaintTrace {
        PaintTrace(index:0,style:.uncertain,points:rows.map { CGPoint(x:1-$0,y:$0) },bend:0)
    }
    let old = segment([0.45,0.55,0.65,0.75])
    expect(segment([0.43,0.48,0.61,0.73,0.80]).agrees(with:old),"matching unequal sample grids")
    expect(!segment([0.45,0.6,0.59]).agrees(with:old),"nonmonotone paint rejected")
    expect(!segment([0.70,0.75,0.8]).agrees(with:old),"short common span rejected")
}
do {
    let a = PaintTrace(index:0,style:.solid,points:[CGPoint(x:0.44,y:0.5),CGPoint(x:0.3,y:0.8)],bend:0)
    func candidate(_ x: Double) -> PaintTrace {
        PaintTrace(index:1,style:.solid,points:[CGPoint(x:0.56,y:0.5),CGPoint(x:x,y:0.62),CGPoint(x:0.7,y:0.8)],bend:0)
    }
    expect(PaintTrace.compatible(a,candidate(0.60)),"widening pair accepted")
    expect(!PaintTrace.compatible(a,candidate(0.34)),"crossing at unmatched knot rejected")
    expect(!PaintTrace.compatible(a,candidate(0.46)),"abrupt narrowing rejected")
    var road = RoadState()
    road.lanes = lines
    road.paintConflict = true
    expect(RoadRibbon(road).fill.isEmpty,"no ribbon across conflicting replay curves")
}
do {
    var road = RoadState()
    expect(PaintEvidence(road) == .unavailable,"empty frame is not fitted")
    road.lanes = lines
    expect(PaintEvidence(road) == .baseline,"straight baseline distinguished from fit")
    road.traces = Array(curvedPaint.prefix(1))
    expect(PaintEvidence(road) == .one,"one inner trace marked separately")
    road.traces = curvedPaint
    expect(PaintEvidence(road) == .pair,"paired fit evidence")
    road.paintConflict = true
    expect(PaintEvidence(road) == .conflict,"geometry rejection takes priority")
}
do {
    var summary = ReviewCoverage(), road = RoadState()
    road.traces = curvedPaint
    road.distance = 12
    summary.observe(road,time:1,measured:true)
    summary.observe(road,time:1,measured:true)
    summary.observe(road,time:.nan,measured:true)
    expect(summary.total == 1 && summary.pairs == 1 && summary.ranged == 1,"coverage ignores duplicate or invalid timestamps")
    road.condition = .dim
    road.traces = []
    summary.observe(road,time:1.1,measured:false)
    expect(summary.total == 2 && summary.dim == 1 && summary.ranged == 1,"dim frame counted separately from calibrated range")
    summary.observe(road,time:0,measured:false)
    expect(summary.total == 1 && summary.pairs == 0 && summary.ranged == 0,"replay rewind clears coverage")
}
expect(inspectImage { x,y in (60..<100).contains(x) && (38..<67).contains(y) ? 255 : (x%10 < 5 ? 90 : 170) } == .glare,"central washout despite textured surroundings")
expect(inspectImage { x,_ in x < 45 ? 255 : (x%10 < 5 ? 90 : 170) } == .normal,"side reflection alone leaves central vision available")
expect(inspectImage { x,y in (60..<100).contains(x) && (38..<67).contains(y) ? 2 : (x%10 < 5 ? 90 : 170) } == .covered,"central blackout despite peripheral texture")
expect(inspectImage { x,_ in x%10 < 5 ? 7 : 55 } == .dim,"dark stripes alone do not indicate lens cover")
do {
    var gate = ImageGate(), mountWatch = MountWatch(origin:level)
    expect(gate.check(.normal,time:.nan) == .recovering && gate.check(.normal,time:1) == .recovering,"invalid frame clock breaks recovery")
    expect(mountWatch.observe(attitude(0,.nan),horizonError:nil,time:1) == .recovering,"invalid motion reading cannot confirm stability")
    expect(mountWatch.observe(level,horizonError:nil,time:2) == nil,"valid attitude recovers after settling")
    expect(mountWatch.observe(level,horizonError:.nan,time:3) == .recovering,"invalid horizon cannot confirm stability")
}
do {
    var state = RoadState(distance:4,lamp:.red,edge:.left)
    var config = Settings()
    config.speedLimit = 80
    state.condition = .dim
    expect(Driving.alerts(state,kmh:90,settings:config) == [.speed],"dim image preserves only GPS limit")
    state.condition = .normal
    state.poseMismatch = true
    expect(Driving.alerts(state,kmh:60,settings:config).isEmpty,"bad pose suppresses leftover alerts")
    state.poseMismatch = false
    state.hasModel = false
    expect(Driving.alerts(state,kmh:60,settings:config).isEmpty,"missing detector blocks stale targets")
    expect(Driving.alerts(state,kmh:.infinity,settings:config).isEmpty,"nonfinite speed suppressed")
}
expect(!Driving.newerFix(9,than:10,now:10) && !Driving.newerFix(10,than:10,now:10),"GPS duplicate and reorder rejected")
expect(Driving.newerFix(10,than:90,now:10),"GPS recovers after clock correction")
expect(!Driving.newerFix(20,than:nil,now:10) && Driving.newerFix(10,than:nil,now:10),"ignore future GPS without blocking first fix")
expect(queueTrial("drift").isEmpty,"side shift invalidates queue history despite overlap")
expect(!QueueWatch.eligible(RoadState(vehicle:rect)),"queue hold requires measured range")
expect(RiskNotice.prioritized(riskTest(1.2)).map { $0.title } == ["前车距离快速缩短","疑似行人横穿"],"one forward warning and separate crossing survive")
expect(RiskNotice.prioritized([riskTest(2.5)[2]]).first?.title == RoadAlert.near.rawValue,"isolated near warning retained")
do {
    var stats = ReviewCoverage()
    for t in [0.0,0.1,1.1,1.2,1.3] { stats.observe(RoadState(condition:.glare),time:t,measured:false) }
    expect(stats.blocked == 5 && stats.longest == 3,"pause streak cannot cross missing time")
    stats.observe(RoadState(),time:1.4,measured:false)
    stats.observe(RoadState(condition:.covered),time:1.5,measured:false)
    expect(stats.longest == 3 && stats.blocked == 6,"good frame resets current pause")
}
do {
    var stats = ReviewCoverage()
    stats.observe(RoadState(condition:.dark),time:3.5,measured:false)
    let report = try JSONSerialization.jsonObject(with: Data(stats.report.utf8)) as? [String:Int]
    expect(report?["start_ms"] == 3500 && report?["paused"] == 1,"report contains relative start and pause count")
    expect(report?.count == 9 && report?["end_ms"] == 3500,"report has numeric aggregates only")
}
do {
    let stripe: [Float] = (0..<45).map { (3...5).contains($0%9) ? 128 : 80 }
    expect(abs(LanePatch.logit(stripe)-10.759218) < 0.001,"Swift lane patch matches Torch reference")
    expect(LanePatch.logit([Float](repeating:100,count:45)) < 3,"uniform patch rejected")
    expect(LanePatch.logit([]) == -.infinity,"incomplete patch rejected")
}
do {
    var pixels = [UInt8](repeating:60,count:640*352*4)
    for y in 0..<352 {
        for x in 317...323 { for c in 0...2 { pixels[(y*640+x)*4+c] = 160 } }
    }
    pixels.withUnsafeBufferPointer {
        let p = Pixels(data:$0.baseAddress!,stride:2560,width:640,height:352)
        let seed = Boundary(slope:0,intercept:0.5)
        let hits = p.patchHits(seed:seed,horizon:0.46,bottom:0.77,masks:[])
        expect(hits.count > 20 && hits.allSatisfy { $0.y < 0.77 && abs($0.x-0.5)<0.01 },"patch sampler tracks stripe above hood")
        expect(p.patchHits(seed:seed,horizon:0.46,bottom:0.77,masks:[CGRect(x:0.48,y:0,width:0.1,height:1)]).isEmpty,"patch masks exclude foreground")
    }
}
func patchExample(_ side: Int, _ shift: Double = 0) -> [CGPoint] {
    let seed = side == 0 ? lines.left : lines.right
    return (0...24).map { i in
        let t = Double(i)/24, y = 0.52+0.22*t
        return CGPoint(x:seed.x(y)+0.06*t*(t-1)+shift,y:y)
    }
}
do {
    let hits = patchExample(0)
    let fit = LanePatch.fit(hits,index:0,seed:lines.left)
    expect(fit != nil && abs((fit?.bend ?? 0)-0.06) < 0.005,"patch fit recovers known quadratic bend")
    expect(LanePatch.fit(Array(hits.prefix(10)),index:0,seed:lines.left) == nil,"patch fit rejects short evidence")
    expect(LanePatch.fit(Array(hits.prefix(9)+hits.suffix(9)),index:0,seed:lines.left) == nil,"patch fit refuses to bridge a large gap")
}
do {
    var watch = PatchWatch()
    let pair = [LanePatch.fit(patchExample(0),index:0,seed:lines.left)!,LanePatch.fit(patchExample(1),index:1,seed:lines.right)!]
    expect(watch.update(pair,time:1).isEmpty && watch.update(pair,time:1.1).count == 2,"patch pair needs second observation")
    expect(watch.update(pair,time:2).isEmpty && watch.update(pair,time:1.9).isEmpty,"patch time gap and rewind discard history")
    expect(watch.update([],time:2).isEmpty && watch.update(pair,time:2.1).isEmpty,"patch loss resets support")
    expect(watch.update([pair[1]],time:2.2).count == 1,"only currently supported side survives")
}
do {
    var experiment = Mount()
    experiment.inspectPatches = true
    var road = RoadState(lanes:lines)
    expect(!experiment.patchesAllowed(road),"patch experiment never enters live capture")
    experiment.reviewBottom = 0.8
    expect(experiment.patchesAllowed(road),"opt-in offline patch experiment")
    road.paintConflict = true
    expect(!experiment.patchesAllowed(road),"patch experiment suppresses conflicting geometry")
    road.paintConflict = false
    road.condition = .dim
    expect(!experiment.patchesAllowed(road),"dim frame suppresses experimental patch inference")
}
print("\(count - failures)/\(count) checks passed")
if failures > 0 { exit(1) }
