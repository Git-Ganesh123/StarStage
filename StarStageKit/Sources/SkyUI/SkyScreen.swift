import SkyCore
import SwiftUI

/// The main screen: the camera (or a drawn night when it's off) with the sky laid over it.
public struct SkyScreen<Background: View>: View {
    private let model: SkyModel
    private let background: Background
    private let openSettings: () -> Void
    private let showHelp: () -> Void

    @State private var isFinding = false
    @State private var isFindingClearSky = false
    @State private var dragged = 0.0
    @State private var waitedLong = false
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(model: SkyModel, openSettings: @escaping () -> Void, showHelp: @escaping () -> Void,
                @ViewBuilder background: () -> Background) {
        self.model = model
        self.openSettings = openSettings
        self.showHelp = showHelp
        self.background = background()
    }

    public var body: some View {
        GeometryReader { proxy in
            let full = CGSize(width: proxy.size.width + proxy.safeAreaInsets.leading + proxy.safeAreaInsets.trailing,
                              height: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom)
            let camera = model.camera(size: full)
            let reading = camera.flatMap { c in model.sky.map { Reading(model: model, camera: c, sky: $0) } }
            ZStack {
                ZStack {
                    LinearGradient(colors: [Palette.night, Palette.dusk], startPoint: .top, endPoint: .bottom)
                    background
                    if let camera, let sky = model.sky {
                        SkyOverlay(sky: sky, camera: camera, target: model.target,
                                   isAligning: model.isAligning, found: reading?.found ?? false,
                                   topInset: proxy.safeAreaInsets.top)
                    }
                }
                .contentShape(.rect)
                .gesture(alignDrag(camera), including: model.isAligning ? .all : .none)
                .ignoresSafeArea()

                Group {
                    if model.locationAccess == .denied {
                        ViewThatFits(in: .vertical) {
                            locationNeeded
                            ScrollView { locationNeeded }
                        }
                    } else {
                        controls(reading: reading, camera: camera)
                    }
                }
                // Any larger and the panel would hide the sky it's describing.
                .dynamicTypeSize(...largestType)
            }
        }
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $isFinding) {
            if let sky = model.sky { FindView(sky: sky, favourites: model.favourites) { model.target = $0 } }
        }
        .sheet(isPresented: $isFindingClearSky) {
            if let observer = model.observer {
                ClearSkyView(observer: observer, clearsHere: Clouds.clears(model.clouds))
            }
        }
        .task(id: model.waiting) {
            waitedLong = false
            guard model.waiting != nil else { return }
            try? await Task.sleep(for: .seconds(15))
            if !Task.isCancelled { waitedLong = true }
        }
        .task(id: model.observer) {
            while !Task.isCancelled {
                await model.checkClouds()
                try? await Task.sleep(for: .seconds(1800))
            }
        }
        .task {
            while !Task.isCancelled {
                model.refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    // MARK: Controls

    private func controls(reading: Reading?, camera: Camera?) -> some View {
        VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Button(action: showHelp) {
                    Image(systemName: "questionmark")
                        .font(.body.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .background(.ultraThinMaterial, in: .circle)
                }
                .buttonStyle(PressStyle())
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .accessibilityShowsLargeContentViewer {
                    Label("How to use StarStage", systemImage: "questionmark")
                }
                .accessibilityLabel("How to use StarStage")
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 8) {
                    notice
                    cloudNotice
                }
            }
            Spacer(minLength: 0)
            if model.isAligning { alignPanel(camera) } else { panel(reading) }
        }
        .padding(16)
        .sensoryFeedback(.success, trigger: reading?.found ?? false) { _, now in now }
        .onChange(of: reading?.found ?? false) { _, found in
            guard found, let title = reading?.title else { return }
            AccessibilityNotification.Announcement("You found \(title)").post()
        }
    }

    @ViewBuilder private var notice: some View {
        if model.compassIsUnsure {
            Label("Compass is unsure. Wave your phone in a figure of eight.", systemImage: "safari")
                .noticeStyle()
        } else if model.cameraAccess == .denied {
            Button(action: openSettings) {
                Label("Camera is off. Turn it on in Settings.", systemImage: "camera")
                    .noticeStyle()
            }
            .buttonStyle(PressStyle())
        }
    }

    /// Kept apart from the other notices: with the camera off, that one never goes away.
    @ViewBuilder private var cloudNotice: some View {
        if Clouds.isCloudy(model.clouds) {
            Button { isFindingClearSky = true } label: {
                Label("Cloudy here. Find clear sky", systemImage: "cloud")
                    .noticeStyle()
            }
            .buttonStyle(PressStyle())
        }
    }

    private func panel(_ reading: Reading?) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                if let reading {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(reading.title).font(.title2.weight(.semibold))
                            if reading.found {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.amber)
                            }
                        }
                        Text(reading.detail)
                            .font(.body).monospacedDigit()
                            .foregroundStyle(.white.opacity(0.85))
                            .lineLimit(stacks ? 5 : 2, reservesSpace: !stacks)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.updatesFrequently)
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.motionUnavailable ? "Can’t tell where you’re pointing" : "Getting ready")
                            .font(.title2.weight(.semibold))
                        Text(waitingFor)
                            .font(.body).foregroundStyle(.white.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                if let object = reading?.object {
                    FavouriteButton(object: object, favourites: model.favourites)
                        .padding(.trailing, -8)   // the heart lines up with the buttons below, not its tap area
                }
                if reading == nil, !model.motionUnavailable { ProgressView() }
            }
            if reading == nil, model.motionUnavailable {
                action("Open Settings", icon: "gear", prominent: true, openSettings)
            } else {
                panelButtons.disabled(reading == nil)
            }
        }
        .panelStyle()
    }

    private var panelButtons: some View {
        buttonLayout {
            if model.target == nil {
                action("Find", icon: "magnifyingglass", prominent: true) { isFinding = true }
            } else {
                action("Stop", icon: "xmark", prominent: true) { model.target = nil }
            }
            action("Align", icon: "arrow.left.and.right", prominent: false) { model.isAligning = true }
        }
    }

    private var waitingFor: String {
        if model.motionUnavailable { return "Turn on Motion & Fitness or Compass Calibration in Settings." }
        if model.observer == nil {
            return waitedLong ? "Still looking. Try moving outside or near a window." : "Finding where you are…"
        }
        return waitedLong ? "Still reading the compass. Wave your phone in a figure of eight." : "Reading the compass…"
    }

    private func alignPanel(_ camera: Camera?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text("Align the names").font(.title2.weight(.semibold))
                    Spacer(minLength: 0)
                    Button { model.yawOffset = 0 } label: {
                        Text("Reset").font(.body.weight(.semibold))
                            .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                            .contentShape(.rect)
                            .padding(.vertical, -11)   // a full-size target without a taller title row
                    }
                    .buttonStyle(PressStyle())
                    .disabled(model.yawOffset == 0)
                    .accessibilityHint("Goes back to the compass direction")
                }
                Text("Drag left or right until a name sits on the real Moon or star.")
                    .font(.body).foregroundStyle(.white.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if stacks {
                HStack(spacing: 10) {
                    nudge("chevron.left", "Move names left", -10, camera)
                    Spacer(minLength: 0)
                    nudge("chevron.right", "Move names right", 10, camera)
                }
                done
            } else {
                HStack(spacing: 10) {
                    nudge("chevron.left", "Move names left", -10, camera)
                    done
                    nudge("chevron.right", "Move names right", 10, camera)
                }
            }
        }
        .panelStyle()
    }

    private var done: some View {
        action("Done", icon: "checkmark", prominent: true) { model.isAligning = false }
    }

    private let largestType = DynamicTypeSize.accessibility3

    /// At the accessibility text sizes two labels no longer fit side by side.
    private var stacks: Bool { typeSize.isAccessibilitySize }
    private var buttonLayout: AnyLayout {
        stacks ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
    }

    private func nudge(_ icon: String, _ label: String, _ points: Double, _ camera: Camera?) -> some View {
        Button {
            if let camera { model.yawOffset = camera.yawOffset(slidingBy: points) }
        } label: {
            Image(systemName: icon).font(.headline)
                .frame(width: 60).frame(minHeight: 50)
                .background(.white.opacity(0.16), in: .capsule)
        }
        .buttonStyle(PressStyle())
        .buttonRepeatBehavior(.enabled)
        .accessibilityLabel(label)
    }

    private func action(_ title: String, icon: String, prominent: Bool, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Label(title, systemImage: icon)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 50)
                .foregroundStyle(prominent ? Palette.night : .white)
                .background(prominent ? AnyShapeStyle(Palette.starlight) : AnyShapeStyle(.white.opacity(0.16)), in: .capsule)
        }
        .buttonStyle(PressStyle())
    }

    private var locationNeeded: some View {
        VStack(spacing: 14) {
            Image(systemName: "location.slash").font(.largeTitle).accessibilityHidden(true)
            Text("StarStage needs your location").font(.title2.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Text("The sky looks different from every place on Earth, so the names depend on where you\u{00A0}are.")
                .fixedSize(horizontal: false, vertical: true)
                .font(.body).foregroundStyle(.white.opacity(0.85))
            action("Open Settings", icon: "gear", prominent: true, openSettings)
        }
        .multilineTextAlignment(.center)
        .panelStyle()
        .padding(16)
    }

    private func alignDrag(_ camera: Camera?) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { drag in
                guard let camera else { return }
                model.yawOffset = camera.yawOffset(slidingBy: drag.translation.width - dragged)
                dragged = drag.translation.width
            }
            .onEnded { _ in dragged = 0 }
    }
}

extension View {
    /// Buttons inside are capsules, so the panel's corners follow them: 25 pt plus 16 pt of padding.
    fileprivate func panelStyle() -> some View {
        padding(16)
            .frame(maxWidth: 480)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 41))
            .background(Palette.night.opacity(0.45), in: .rect(cornerRadius: 41))
    }

    fileprivate func noticeStyle() -> some View {
        font(.footnote.weight(.semibold))
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .frame(minHeight: 44)
            .background(.ultraThinMaterial, in: .rect(cornerRadius: 22))
            .background(Palette.night.opacity(0.45), in: .rect(cornerRadius: 22))
    }
}
