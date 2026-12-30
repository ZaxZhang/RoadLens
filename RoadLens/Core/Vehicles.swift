import Foundation

/// Built-in body styles and user-named cars share the same selector.
/// Display names are never used as identifiers for camera settings.
enum VehicleStyle: String, CaseIterable {
    case standard, sedan, suv, mpv, hatchback, wagon, coupe, pickup, van

    var title: String {
        switch self {
        case .standard: return "通用"
        case .sedan: return "轿车"
        case .suv: return "SUV"
        case .mpv: return "MPV"
        case .hatchback: return "两厢车"
        case .wagon: return "旅行车"
        case .coupe: return "跑车"
        case .pickup: return "皮卡"
        case .van: return "轻型客车"
        }
    }
}

struct Vehicle: Identifiable, Codable, Equatable {
    let id: String
    let title: String

    init(_ style: VehicleStyle) {
        id = style.rawValue
        title = style.title
    }

    fileprivate init(name: String) {
        id = UUID().uuidString
        title = name
    }
}

struct Vehicles: Codable, Equatable {
    struct Calibration: Codable, Equatable {
        let height: Double
        let horizon: Double
        var lensCM: Int?
    }

    static let standard = Vehicle(.standard)
    static let styles = VehicleStyle.allCases.map { Vehicle($0) }
    private(set) var custom = [Vehicle]()
    private(set) var selectedID = standard.id
    // The active values stay in Settings.height and .horizon for compatibility.
    fileprivate var saved = [String: Calibration]()

    var selected: Vehicle { find(selectedID) ?? Self.standard }
    fileprivate func find(_ id: String) -> Vehicle? {
        Self.styles.first { $0.id == id } ?? custom.first { $0.id == id }
    }

    func validName(_ input: String) -> String? {
        let name = input.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        guard (1...24).contains(name.count), !(Self.styles + custom).contains(where: {
            $0.title.caseInsensitiveCompare(name) == .orderedSame
        }) else { return nil }
        return name
    }

    fileprivate mutating func select(_ vehicle: Vehicle) {
        selectedID = vehicle.id
    }

    fileprivate mutating func add(_ vehicle: Vehicle) {
        custom.append(vehicle)
    }

    fileprivate mutating func remove(_ id: String) {
        custom.removeAll { $0.id == id }
        saved[id] = nil
    }
}

extension Settings {
    var vehicles: Vehicles { vehicleData ?? Vehicles() }

    mutating func selectVehicle(_ id: String) {
        var list = vehicles
        guard let next = list.find(id), next.id != list.selected.id else { return }
        list.saved[list.selected.id] = .init(height: height, horizon: horizon, lensCM: lensCM)
        let previous = list.saved.removeValue(forKey: next.id)
        height = previous?.height ?? Mount().height
        horizon = previous?.horizon ?? Mount().horizon
        lensCM = previous?.lensCM
        list.select(next)
        vehicleData = list
    }

    @discardableResult
    mutating func addVehicle(_ input: String) -> Bool {
        var list = vehicles
        guard let name = list.validName(input) else { return false }
        let vehicle = Vehicle(name: name)
        list.add(vehicle)
        vehicleData = list
        selectVehicle(vehicle.id)
        return true
    }

    mutating func removeVehicle(_ id: String) {
        guard vehicles.custom.contains(where: { $0.id == id }) else { return }
        if vehicles.selected.id == id { selectVehicle(Vehicles.standard.id) }
        vehicleData?.remove(id)
    }
}
