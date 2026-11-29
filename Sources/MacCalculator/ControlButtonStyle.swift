import SwiftUI

/// Hit-test the entire label, including padding and otherwise transparent space.
/// Size labels inside Button so the visual bounds and the clickable bounds agree.
struct ControlButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @State private var hovering = false
    var selected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .background {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.primary.opacity(!enabled ? 0 : configuration.isPressed ? 0.14 : hovering ? 0.09 : selected ? 0.07 : 0))
                    .allowsHitTesting(false)
            }
            .onHover { hovering = $0 }
    }
}
