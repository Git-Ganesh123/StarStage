import Foundation
import Observation
import SkyCore

@Observable @MainActor
public final class SkyModel {
    public enum Access: Sendable { case undecided, allowed, denied }

    public var cameraAccess = Access.undecided
    public var locationAccess = Access.undecided
    public var observer: Observer? { didSet { if observer != oldValue { refresh() } } }
    /// North, west, up into device axes. Nil until the phone's sensors report.
    public var attitude: Matrix?
    public var motionUnavailable = false
    /// Degrees either way, from the compass. Negative when it has no reading.
    public var headingError: Double?

    /// The camera's angle along the long side of its image, and that image's shape.
    public var fieldOfView = 67.0
    public var imageLong = 4.0
    public var imageShort = 3.0

    public internal(set) var sky: Sky?
    public internal(set) var target: SkyObject? { didSet { if target != oldValue { targetRise = nil; updateTargetRise() } } }
    /// When a target that has set comes back up.
    private(set) var targetRise: Date?
    public internal(set) var yawOffset = 0.0
    public internal(set) var isAligning = false

    var clouds: [Clouds.Hour] = []

    let catalogue: Catalogue
    let favourites: Favourites

    public init(favourites: Favourites) {
        self.favourites = favourites
        do { catalogue = try Catalogue.bundled() } catch {
            preconditionFailure("The sky data that ships inside the app can't be read: \(error)")
        }
    }

    public func refresh(at chosen: Date? = nil) {
        guard let observer else { return }
        var date = chosen ?? .now
        #if DEBUG
        // Lets the App Store pictures show the same evening every time.
        let fixed = UserDefaults.standard.double(forKey: "skyTime")
        if chosen == nil, fixed > 0 { date = Date(timeIntervalSince1970: fixed) }
        #endif
        sky = Sky(catalogue: catalogue, observer: observer, date: date)
        updateTargetRise()
    }

    /// Worked out here, once a second at most, because the panel redraws with every movement.
    private func updateTargetRise() {
        guard let target, let sky, let placed = sky.object(id: target.id), !placed.isUp else {
            targetRise = nil
            return
        }
        if let targetRise, targetRise > sky.date { return }
        targetRise = Sky.nextRise(of: target, observer: sky.observer, after: sky.date)
    }

    enum Waiting { case location, compass }

    /// What the first reading still needs, once permission is settled.
    var waiting: Waiting? {
        guard locationAccess == .allowed, !motionUnavailable else { return nil }
        return observer == nil ? .location : attitude == nil ? .compass : nil
    }

    /// Quietly keeps the last forecast when there's no connection: the sky itself doesn't need one.
    func checkClouds() async {
        #if DEBUG
        // Lets the simulator walk-through reach the cloudy screens in any weather.
        if ProcessInfo.processInfo.arguments.contains("-pretendCloudy") {
            clouds = [Clouds.Hour(start: .now, cloud: 95), Clouds.Hour(start: .now.addingTimeInterval(10800), cloud: 10)]
            return
        }
        #endif
        guard let observer, let hours = try? await Clouds().here(observer) else { return }
        clouds = hours
    }

    func camera(size: CGSize) -> Camera? {
        guard let attitude, size.width > 0 else { return nil }
        return Camera(attitude: attitude, yawOffset: yawOffset, size: size,
                      focalLength: Camera.focalLength(fieldOfView: fieldOfView, imageLong: imageLong,
                                                      imageShort: imageShort, filling: size))
    }

    var compassIsUnsure: Bool {
        guard let headingError else { return false }
        return headingError < 0 || headingError > 25
    }
}

/// What the panel at the bottom says about the current view.
struct Reading: Equatable {
    var title: String
    var detail: String
    var found = false
    /// What the title names, if it can be a favourite.
    var object: SkyObject?

    @MainActor init(model: SkyModel, camera: Camera, sky: Sky) {
        if let target = model.target, let placed = sky.object(id: target.id) {
            title = target.name
            object = target
            let away = angularSeparation(placed.direction, camera.centre)
            if !placed.isUp {
                let rise = model.targetRise.map { " Rises at \($0.formatted(date: .omitted, time: .shortened))." }
                detail = "Below the horizon now." + (rise ?? "")
            } else if away < 4 {
                found = true
                detail = "You found it. \(target.detail)."
            } else {
                detail = "\(Self.turn(camera.guideAngle(to: placed.direction))), \(Int(away.rounded()))° to go"
            }
        } else if Horizontal(camera.centre).altitude < -5 {
            title = "Look up"
            detail = "You’re pointing at the ground."
        } else if let near = sky.nearest(to: camera.centre, within: 6) {
            title = near.object.name
            object = near.object.canBeFavourite ? near.object : nil
            detail = near.object.kind == .moon
                ? "\(Int((sky.moonIllumination * 100).rounded()))% lit, \(near.position.words)"
                : near.object.detail
        } else {
            title = "Look around"
            detail = "Put the circle over a star to see its name."
        }
    }

    /// 0 is right, and angles turn clockwise.
    static func turn(_ angle: Double) -> String {
        let names = ["Turn right", "Turn right and down", "Tilt down", "Turn left and down",
                     "Turn left", "Turn left and up", "Tilt up", "Turn right and up"]
        return names[(Int((angle / (.pi / 4)).rounded()) + 8) % 8]
    }
}
