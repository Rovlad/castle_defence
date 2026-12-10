import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255,
                  opacity: opacity)
    }
}

/// Colours carried over from the browser prototype.
enum Theme {
    static let backgroundTop = Color(hex: 0x182a3c)
    static let backgroundBottom = Color(hex: 0x060d17)
    static let panel = Color(hex: 0x101e2b)
    static let panelBorder = Color(hex: 0x304455)
    static let card = Color(hex: 0x122537)
    static let cardBorder = Color(hex: 0xa28b5c)
    static let text = Color(hex: 0xe3edf5)
    static let dim = Color(hex: 0x9fb8cb)
    static let value = Color(hex: 0xf4dca3)
    static let title = Color(hex: 0xecd5a4)
    static let gold = Color(hex: 0xdfbd7a)
    static let ink = Color(hex: 0x151c26)
}

/// Rounded panel background used by the HUD blocks.
struct PanelBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: 12).fill(Theme.panel))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.panelBorder, lineWidth: 1))
    }
}

extension View {
    func panel() -> some View {
        modifier(PanelBackground())
    }
}

/// The prototype's two button looks: dark steel, or gold for the main action.
struct GameButtonFace: View {
    let gold: Bool
    let pressed: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(LinearGradient(colors: gold ? [Color(hex: 0xe4bf72), Color(hex: 0xb5823e)]
                                              : [Color(hex: 0x263e52), Color(hex: 0x172b3e)],
                                 startPoint: .top, endPoint: .bottom))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(gold ? Color(hex: 0xf0d9a2) : Color(hex: 0x4d6b80), lineWidth: 1))
            .brightness(pressed ? 0.12 : 0)
            .opacity(isEnabled ? 1 : 0.45)
    }
}

struct GameButtonStyle: ButtonStyle {
    var gold = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(gold ? Theme.ink : Color.white)
            .padding(.vertical, 12)
            .padding(.horizontal, 20)
            .frame(minHeight: 48)
            .background(GameButtonFace(gold: gold, pressed: configuration.isPressed))
    }
}

/// A UIKit touch surface that reports finger down / up. Unlike SwiftUI gestures,
/// several of these work at the same time, so you can hold a turn button with one
/// thumb and tap Fire with the other.
struct PressPad: UIViewRepresentable {
    var onChange: (Bool) -> Void

    func makeUIView(context: Context) -> PressPadView {
        let view = PressPadView()
        view.onChange = onChange
        return view
    }

    func updateUIView(_ uiView: PressPadView, context: Context) {
        uiView.onChange = onChange
    }
}

final class PressPadView: UIView {
    var onChange: ((Bool) -> Void)?
    private var touchCount = 0

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let wasIdle = touchCount == 0
        touchCount += touches.count
        if wasIdle { onChange?(true) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        release(touches.count)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        release(touches.count)
    }

    private func release(_ count: Int) {
        guard touchCount > 0 else { return }
        touchCount = max(0, touchCount - count)
        if touchCount == 0 { onChange?(false) }
    }
}

/// Large hold-or-tap control used for Left / Fire / Right.
struct ControlButton: View {
    let title: String
    var gold = false
    let onChange: (Bool) -> Void
    @State private var pressed = false

    var body: some View {
        Text(title)
            .font(.system(size: 19, weight: .bold))
            .foregroundStyle(gold ? Theme.ink : Color.white)
            .frame(maxWidth: .infinity)
            .frame(height: 66)
            .background(GameButtonFace(gold: gold, pressed: pressed))
            .overlay(PressPad { down in
                pressed = down
                onChange(down)
            })
            .accessibilityElement()
            .accessibilityLabel(title)
            .accessibilityAddTraits(.isButton)
            // VoiceOver activation counts as a short press.
            .accessibilityAction {
                onChange(true)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    onChange(false)
                }
            }
    }
}
