import SkyUI
import SwiftUI

@main
struct StarStageApp: App {
    // Made here, once: a view can be made many times, and each would read the star data and favourites again.
    @State private var model = SkyModel(favourites: Favourites(phone: .standard, cloud: .default))

    var body: some Scene {
        WindowGroup { RootView(model: model) }
    }
}

struct RootView: View {
    let model: SkyModel

    @State private var sensors = Sensors()
    @State private var camera = CameraFeed()
    @State private var isLooking = false
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            if isLooking {
                SkyScreen(model: model, openSettings: openSettings, showHelp: { isLooking = false }) {
                    CameraPreview(session: camera.session)
                        .opacity(camera.isRunning ? 1 : 0)
                        .animation(.easeOut(duration: 0.3), value: camera.isRunning)
                }
                #if targetEnvironment(simulator)
                .simultaneousGesture(DragGesture().onChanged { sensors.look(by: $0, model: model) }
                    .onEnded { _ in sensors.endLook() }, including: model.isAligning ? .none : .all)
                #endif
                .transition(.opacity)
            } else {
                EntryView { isLooking = true }.transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.45), value: isLooking)
        .onChange(of: isLooking) { _, looking in
            UIApplication.shared.isIdleTimerDisabled = looking
            if looking { open() } else { close() }
        }
        .onChange(of: model.locationAccess) { startCamera() }
        .onChange(of: scenePhase) { _, phase in
            // Access may have changed in Settings.
            if phase == .active, isLooking { open() }
        }
    }

    private func open() {
        sensors.start(model)
        startCamera()
    }

    /// Asks for the camera only once location is settled, so the two questions never stack up.
    private func startCamera() {
        guard isLooking, model.locationAccess == .allowed else { return }
        Task { await camera.start(model) }
    }

    private func close() {
        sensors.stop()
        camera.stop()
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}
