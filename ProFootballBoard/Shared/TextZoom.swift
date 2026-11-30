import Observation
import SwiftUI

/// App-wide text zoom: a step on the Dynamic Type scale shared by every window. `nil` follows the system setting.
struct TextZoomSteps: Equatable {
    static let scale: [DynamicTypeSize] = [.xSmall, .small, .medium, .large, .xLarge, .xxLarge, .xxxLarge,
                                           .accessibility1, .accessibility2, .accessibility3]

    private(set) var index: Int?

    init(index: Int? = nil) {
        self.index = index.map { min(max($0, 0), Self.scale.count - 1) }
    }

    var size: DynamicTypeSize? { index.map { Self.scale[$0] } }

    /// Where the system setting sits on the scale (sizes beyond accessibility3 count as the top step).
    static func position(of size: DynamicTypeSize) -> Int {
        scale.firstIndex(of: size) ?? (size > scale[scale.count - 1] ? scale.count - 1 : 0)
    }

    func canZoomIn(system: DynamicTypeSize) -> Bool { (index ?? Self.position(of: system)) < Self.scale.count - 1 }
    func canZoomOut(system: DynamicTypeSize) -> Bool { (index ?? Self.position(of: system)) > 0 }

    mutating func zoomIn(system: DynamicTypeSize) {
        guard canZoomIn(system: system) else { return }
        index = (index ?? Self.position(of: system)) + 1
    }

    mutating func zoomOut(system: DynamicTypeSize) {
        guard canZoomOut(system: system) else { return }
        index = (index ?? Self.position(of: system)) - 1
    }

    mutating func reset() { index = nil }
}

@Observable @MainActor
final class TextZoom {
    static let key = "pfb.textZoom.v1"

    private(set) var steps: TextZoomSteps {
        didSet { if steps != oldValue { save() } }
    }
    /// The system's own size, kept current by each window so steps start from what the viewer already has.
    var system: DynamicTypeSize = .large
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        steps = TextZoomSteps(index: defaults.object(forKey: Self.key) as? Int)
    }

    private func save() {
        if let i = steps.index { defaults.set(i, forKey: Self.key) } else { defaults.removeObject(forKey: Self.key) }
    }

    var size: DynamicTypeSize? { steps.size }
    var canZoomIn: Bool { steps.canZoomIn(system: system) }
    var canZoomOut: Bool { steps.canZoomOut(system: system) }
    var isActualSize: Bool { steps.index == nil }
    func zoomIn() { steps.zoomIn(system: system) }
    func zoomOut() { steps.zoomOut(system: system) }
    func reset() { steps.reset() }
}

/// Applies the zoom to a scene root and turns a trackpad or two-finger pinch into steps.
struct TextZoomModifier: ViewModifier {
    let zoom: TextZoom
    @Environment(\.dynamicTypeSize) private var system
    @GestureState private var pinching = false
    @State private var stepped: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .transformEnvironment(\.dynamicTypeSize) { if let s = zoom.size { $0 = s } }
            .onChange(of: system, initial: true) { _, new in zoom.system = new }
            .onChange(of: pinching) { _, active in if !active { stepped = 1 } }
            .simultaneousGesture(
                MagnifyGesture()
                    .onChanged { value in
                        let ratio = value.magnification / stepped
                        if ratio > 1.18 { zoom.zoomIn(); stepped = value.magnification }
                        else if ratio < 0.85 { zoom.zoomOut(); stepped = value.magnification }
                    }
                    .updating($pinching) { _, state, _ in state = true }
            )
    }
}

extension View {
    func textZoom(_ zoom: TextZoom) -> some View { modifier(TextZoomModifier(zoom: zoom)) }
}

/// Smaller, larger and reset, for touch screens.
struct TextSizeControl: View {
    @Environment(TextZoom.self) private var zoom

    var body: some View {
        HStack(spacing: 12) {
            Button { zoom.zoomOut() } label: { Image(systemName: "textformat.size.smaller").frame(minWidth: 44, minHeight: 44) }
                .disabled(!zoom.canZoomOut)
                .accessibilityLabel("Smaller text")
            Button { zoom.zoomIn() } label: { Image(systemName: "textformat.size.larger").frame(minWidth: 44, minHeight: 44) }
                .disabled(!zoom.canZoomIn)
                .accessibilityLabel("Larger text")
            Spacer()
            Button("Actual Size") { zoom.reset() }.disabled(zoom.isActualSize)
        }
        .buttonStyle(.bordered)
    }
}
