import CoreLocation
import CoreMotion
import SkyCore
import SkyUI
import SwiftUI
import os

/// Feeds the phone's place and pointing into the model. Nothing here is stored or sent anywhere.
@MainActor
final class Sensors: NSObject, @preconcurrency CLLocationManagerDelegate {
    private let location = CLLocationManager()
    private let motion = CMMotionManager()
    private var smoother = AttitudeSmoother()
    private weak var model: SkyModel?
    private let log = Logger(subsystem: "StarStage", category: "Sensors")

    func start(_ model: SkyModel) {
        self.model = model
        location.delegate = self
        location.desiredAccuracy = kCLLocationAccuracyKilometer
        location.distanceFilter = 1000
        updateAccess()
        if location.authorizationStatus == .notDetermined { location.requestWhenInUseAuthorization() }
        startMotion()
    }

    func stop() {
        location.stopUpdatingLocation()
        location.stopUpdatingHeading()
        motion.stopDeviceMotionUpdates()
    }

    private func updateAccess() {
        switch location.authorizationStatus {
        case .notDetermined:
            model?.locationAccess = .undecided
        case .authorizedAlways, .authorizedWhenInUse:
            model?.locationAccess = .allowed
            #if DEBUG
            // Lets the simulator walk-through see the wait for a location.
            if !ProcessInfo.processInfo.arguments.contains("-neverLocate") { location.startUpdatingLocation() }
            #else
            location.startUpdatingLocation()
            #endif
            location.startUpdatingHeading()
        default:
            model?.locationAccess = .denied
        }
    }

    private func startMotion() {
        #if targetEnvironment(simulator)
        if model?.attitude == nil { model?.attitude = Camera.attitude(lookingAt: looking) }
        #else
        guard motion.isDeviceMotionAvailable,
              CMMotionManager.availableAttitudeReferenceFrames().contains(.xTrueNorthZVertical) else {
            model?.motionUnavailable = true
            return
        }
        guard !motion.isDeviceMotionActive else { return }
        smoother = AttitudeSmoother()
        motion.deviceMotionUpdateInterval = 1 / 60
        motion.showsDeviceMovementDisplay = true   // lets iOS ask for the figure-of-eight when it needs one
        motion.startDeviceMotionUpdates(using: .xTrueNorthZVertical, to: .main) { [weak self] data, error in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let data {
                    self.model?.motionUnavailable = false
                    self.receive(data)
                } else if let error {
                    self.log.error("Motion failed: \(error.localizedDescription, privacy: .public)")
                    self.model?.motionUnavailable = (error as NSError).code != Int(CMErrorDeviceRequiresMovement.rawValue)
                }
            }
        }
        #endif
    }

    private func receive(_ data: CMDeviceMotion) {
        let m = data.attitude.rotationMatrix
        let attitude = Matrix(rows: [
            Vector(m.m11, m.m12, m.m13), Vector(m.m21, m.m22, m.m23), Vector(m.m31, m.m32, m.m33),
        ])
        model?.attitude = smoother.add(attitude)
    }

    // MARK: Location

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { updateAccess() }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let place = locations.last?.coordinate else { return }
        model?.observer = Observer(latitude: place.latitude, longitude: place.longitude)
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading heading: CLHeading) {
        model?.headingError = heading.headingAccuracy
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Core Location keeps trying, and the screen says it is still looking.
        log.error("Location failed: \(error.localizedDescription, privacy: .public)")
    }

    // MARK: Simulator

    #if targetEnvironment(simulator)
    /// The simulator has no compass, so dragging looks around.
    private var looking: Horizontal = {
        // The App Store pictures choose where to look, as "-look 25,50".
        let chosen = (UserDefaults.standard.string(forKey: "look") ?? "").split(separator: ",").compactMap { Double($0) }
        return chosen.count == 2 ? Horizontal(azimuth: chosen[0], altitude: chosen[1]) : Horizontal(azimuth: 60, altitude: 40)
    }()
    private var lookStart: Horizontal?

    func look(by drag: DragGesture.Value, model: SkyModel) {
        let from = lookStart ?? looking
        lookStart = from
        looking = Horizontal(azimuth: from.azimuth - drag.translation.width / 8,
                             altitude: max(-30, min(88, from.altitude + drag.translation.height / 8)))
        model.attitude = Camera.attitude(lookingAt: looking)
    }

    func endLook() { lookStart = nil }
    #endif
}
