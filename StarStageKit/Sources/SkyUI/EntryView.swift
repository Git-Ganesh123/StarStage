import SwiftUI

/// The first page: a moving night sky, three short demonstrations and one button.
public struct EntryView: View {
    private let start: () -> Void
    private let frozenAt: Double?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var opened = Date.now
    @State private var step = HowToStep.lift
    @State private var stepStarted = Date.now
    @State private var entered = false
    @State private var chose = false
    @State private var pausedAt: Date?
    @State private var words: [Int: CGRect] = [:]
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    private static let stepLength = 5.5

    public init(start: @escaping () -> Void) {
        self.init(start: start, step: .lift, frozenAt: nil)
    }

    /// `frozenAt` draws one instant, for still previews.
    init(start: @escaping () -> Void, step: HowToStep, frozenAt: Double?) {
        self.start = start
        self.frozenAt = frozenAt
        _step = State(initialValue: step)
        _entered = State(initialValue: frozenAt != nil)
    }

    private var paused: Bool { frozenAt != nil || pausedAt != nil || reduceMotion || scenePhase == .background }

    public var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: paused)) { timeline in
                NightSky(time: frozenAt ?? (pausedAt ?? timeline.date).timeIntervalSince(opened),
                         still: reduceMotion, words: Array(words.values))
            }
            content
        }
        .preferredColorScheme(.dark)
        .onAppear { entered = true }
        .task(id: [stepStarted, pausedAt]) { await advanceWhenDone() }
    }

    private var content: some View {
        VStack(spacing: 12) {
            GeometryReader { proxy in
                let page = page(height: proxy.size.height).frame(maxWidth: .infinity)
                // Scrolls only when large text needs the room.
                ViewThatFits(in: .vertical) {
                    page.frame(minHeight: proxy.size.height)
                    ScrollView { page }
                }
            }
            // Outside the scrolling part, so it's in reach at every text size.
            Button(action: start) {
                Text("Look up")
                    .font(.headline)
                    .foregroundStyle(Palette.night)
                    .frame(maxWidth: 420, minHeight: 54)
                    .background(Palette.starlight, in: .capsule)
            }
            .buttonStyle(PressStyle())
            .accessibilityHint("Opens the camera")
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
        .foregroundStyle(.white)
    }

    private func page(height: Double) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                Text("StarStage")
                    .font(.system(.largeTitle, design: .serif, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                Text("Point at the sky and see what’s there.")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { words[0] = $0 }
            .entrance(entered, order: 0)

            Spacer(minLength: 12)
            demonstration(height: min(360, height * (typeSize.isAccessibilitySize ? 0.35 : 0.46)))
                .entrance(entered, order: 1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
        .padding(.top, 20)
    }

    private func demonstration(height: Double) -> some View {
        VStack(spacing: 14) {
            TimelineView(.animation(minimumInterval: 1 / 60, paused: paused)) { timeline in
                HowToStage(step: step, progress: progress(at: timeline.date))
            }
            .frame(height: height)

            // Every caption is laid out, so the button below never moves between steps.
            ZStack(alignment: .top) {
                ForEach(HowToStep.allCases) { item in
                    VStack(spacing: 4) {
                        Text(item.title).font(.headline)
                        Text(item.text).font(.subheadline).foregroundStyle(.white.opacity(0.85))
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .opacity(item == step ? 1 : 0)
                    .animation(.easeOut(duration: 0.15), value: step)
                    .accessibilityHidden(item != step)
                }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { words[1] = $0 }
            HStack(spacing: 0) {
                ForEach(HowToStep.allCases) { item in
                    Button { choose(item) } label: {
                        Capsule()
                            .fill(.white.opacity(item == step ? 1 : 0.4))
                            .frame(width: item == step ? 20 : 7, height: 7)
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Step \(item.rawValue + 1): \(item.title)")
                    .accessibilityAddTraits(item == step ? .isSelected : [])
                }
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: step)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .trailing) { if !reduceMotion { pauseButton } }
        }
        .contentShape(.rect)
        // Alongside scrolling, which a plain gesture would block.
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { drag in
            guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
            let next = step.rawValue + (drag.translation.width < 0 ? 1 : -1)
            if let item = HowToStep(rawValue: next) { choose(item) }
        })
    }

    private var pauseButton: some View {
        Button(action: togglePause) {
            Image(systemName: pausedAt == nil ? "pause.fill" : "play.fill")
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.75))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityLabel(pausedAt == nil ? "Pause animation" : "Play animation")
    }

    private func togglePause() {
        guard let paused = pausedAt else { return pausedAt = .now }
        // Carry on from the same instant.
        let gap = Date.now.timeIntervalSince(paused)
        opened += gap
        stepStarted += gap
        pausedAt = nil
    }

    private func progress(at date: Date) -> Double {
        if let frozenAt { return frozenAt / Self.stepLength }
        // Reduce Motion shows the finished picture of each step.
        return reduceMotion ? 1 : min(1, (pausedAt ?? date).timeIntervalSince(stepStarted) / Self.stepLength)
    }

    private func show(_ item: HowToStep) {
        stepStarted = .now
        step = item
    }

    /// Someone who picks a step gets to stay on it.
    private func choose(_ item: HowToStep) {
        chose = true
        show(item)
        // While paused, a step shows its finished picture.
        if let pausedAt { stepStarted = pausedAt - Self.stepLength }
    }

    private func advanceWhenDone() async {
        // VoiceOver could still be reading this step's words.
        guard !paused, !voiceOver else { return }
        try? await Task.sleep(for: .seconds(Self.stepLength - Date.now.timeIntervalSince(stepStarted)))
        guard !Task.isCancelled else { return }
        show(chose ? step : HowToStep(rawValue: (step.rawValue + 1) % HowToStep.allCases.count)!)
    }
}

private struct Entrance: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let shown: Bool
    let order: Int

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .blur(radius: shown || reduceMotion ? 0 : 4)
            .offset(y: shown || reduceMotion ? 0 : 12)
            .animation(.easeOut(duration: 0.3).delay(Double(order) * 0.1), value: shown)
    }
}

extension View {
    fileprivate func entrance(_ shown: Bool, order: Int) -> some View { modifier(Entrance(shown: shown, order: order)) }
}
