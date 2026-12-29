import SwiftUI

// Signal Ledger 设计令牌（唯一来源）。数值来自 reports/ui-audit/signal-ledger/tokens.json，
// 由 #49 迁移规格定稿；不得在其它文件内再写 RGB 字面量。

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }

    /// 随系统浅色/深色外观切换的令牌色。
    static func dynamic(light: UInt32, dark: UInt32, alpha: Double = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [.aqua, .darkAqua])
            let hex = match == .darkAqua ? dark : light
            return NSColor(
                srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: CGFloat(alpha)
            )
        })
    }
}

enum Theme {
    // rail：始终深墨渐变，不随浅色变白
    static let railTop = Color(hex: 0x121B2C)
    static let railBottom = Color(hex: 0x0A101A)
    static let railText = Color(hex: 0xFFFFFF)
    static let railTextSecondary = Color.white.opacity(0.62)
    static let railTextMuted = Color.white.opacity(0.50)
    static let railTextTertiary = Color.white.opacity(0.40)
    static let railField = Color.white.opacity(0.065)
    static let railHover = Color.white.opacity(0.05)
    static let railSelection = Color.white.opacity(0.115)
    static let railHairline = Color.white.opacity(0.08)
    static var railGradient: LinearGradient {
        LinearGradient(colors: [railTop, railBottom], startPoint: .top, endPoint: .bottom)
    }

    // workspace（跟随外观）
    static let canvas = Color.dynamic(light: 0xF2F4F9, dark: 0x0C111A)
    static let surface = Color.dynamic(light: 0xFFFFFF, dark: 0x151D2B)
    static let surfaceRaised = Color.dynamic(light: 0xFFFFFF, dark: 0x1C2638)
    static let field = Color.dynamic(light: 0xF4F6FB, dark: 0x1A2333)
    static let fieldFocused = Color.dynamic(light: 0xFFFFFF, dark: 0x1E2A3D)
    static let ink = Color.dynamic(light: 0x121A2A, dark: 0xF0F4FB)
    static let inkSecondary = Color.dynamic(light: 0x56637A, dark: 0x9BA9BF)
    static let inkMuted = Color.dynamic(light: 0x627087, dark: 0x818FA6)   // 文本安全三级色（四底 ≥4.5）
    static let hairline = Color.dynamic(light: 0xDCE2EC, dark: 0x283347)
    static let hairlineStrong = Color.dynamic(light: 0xC5CEDD, dark: 0x34425A)
    static let hoverWash = Color.dynamic(light: 0xF3F5FA, dark: 0x1C2739)
    static let warning = Color.dynamic(light: 0xB8420F, dark: 0xFFA07A)
    static let danger = Color.dynamic(light: 0xC23743, dark: 0xFF7D88)      // 文本安全红

    // 条目强调色：cobalt（主色）
    static let accent = Color(hex: 0x4262FF)          // 图形/标记（不做正文文字）
    static let accentDeep = Color(hex: 0x2541D8)
    static let accentText = Color.dynamic(light: 0x2A48E0, dark: 0x98A8FF)
    static let accentWash = Color.dynamic(light: 0xEEF1FF, dark: 0x1D2740)
    static let onAccent = Color(hex: 0xFFFFFF)
    // 主按钮禁用态（#40）：可辨识但不抢眼的中间档；与画布/面板边界 ≥3:1，禁用文字仍 ≥4.5
    static let buttonDisabledFill = Color.dynamic(light: 0xE6EAF4, dark: 0x1F2A3C)
    static let buttonDisabledStroke = Color.dynamic(light: 0x7E8BA1, dark: 0x5B6B85)

    // 状态色（文本安全档）
    static let success = Color.dynamic(light: 0x0B7D5C, dark: 0x6AD8B3)
    static let successSoft = Color.dynamic(light: 0xE7F2EF, dark: 0x233B41)
    static let warningSoft = Color.dynamic(light: 0xF8ECE7, dark: 0x3A3238)
    static let dangerSoft = Color.dynamic(light: 0xF9EBEC, dark: 0x3A2C3A)
    static let info = Color.dynamic(light: 0x0B6F81, dark: 0x6CD1E3)
    static let neutral = Color.dynamic(light: 0x56637A, dark: 0x9BA9BF)
    static let infoSoft = Color.dynamic(light: 0xE7F1F2, dark: 0x233A48)
    static let neutralSoft = Color.dynamic(light: 0xEEEFF2, dark: 0x2A3343)

    // 终端（恒深）
    static let consoleBase = Color(hex: 0x0B101A)
    static let consoleText = Color(hex: 0xDCE3EE)
    static let consoleTextDanger = Color(hex: 0xFF9A8F)

    // 形状与间距刻度
    static let radiusPanel: CGFloat = 22
    static let radiusRow: CGFloat = 14
    static let radiusField: CGFloat = 11
    static let radiusCompact: CGFloat = 9
    static let radiusTick: CGFloat = 2
    static let railWidth: CGFloat = 272
    static let listPanelWidth: CGFloat = 292

    static let primaryGradient = LinearGradient(
        colors: [Color(hex: 0x4262FF), Color(hex: 0x2541D8)],
        startPoint: .top, endPoint: .bottom
    )
}

struct Palette {
    let scheme: ColorScheme

    // 变量名沿用旧称，避免 300+ 处调用点重命名；右侧注释是 Signal Ledger 令牌名。

    var paper: Color { Theme.canvas }                       // workspace.canvas
    var paperRaised: Color { Theme.surface }                // workspace.surface
    var paperDeep: Color { Theme.surfaceRaised }            // workspace.surfaceRaised
    var ink: Color { Theme.ink }                            // workspace.ink
    var inkSoft: Color { Theme.inkSecondary }               // workspace.inkSecondary
    var inkFaint: Color { Theme.inkMuted }                  // workspace.inkMuted（文本安全三级）
    var line: Color { Theme.hairline }                      // workspace.hairline
    var borderControl: Color { Theme.hairlineStrong }       // workspace.hairlineStrong
    var card: Color { Theme.field }                         // workspace.field
    var signal: Color { Theme.accent }                      // accent.cobalt.base（图形标记）
    var accentSolid: Color { Theme.accentDeep }             // accent.cobalt.deep
    var accentText: Color { Theme.accentText }              // accent.cobalt 可读档
    var signalSoft: Color { Theme.accentWash }              // accent.cobalt.wash
    var verified: Color { Theme.success }                   // status.success
    var verifiedSoft: Color { Theme.successSoft }
    var statusWarning: Color { Theme.warning }              // status.warning
    var statusWarningSoft: Color { Theme.warningSoft }
    var danger: Color { Theme.danger }                      // status.danger（文本安全）
    var dangerSoft: Color { Theme.dangerSoft }
    var statusInfo: Color { Theme.info }                    // status.info
    var statusNeutral: Color { Theme.neutral }              // status.neutral
    var console: Color { Theme.consoleBase }                // console.base
    var consoleText: Color { Theme.consoleText }            // console.text
    var consoleTextDanger: Color { Theme.consoleTextDanger } // console.textDanger
    var shadow: Color { Color.black.opacity(scheme == .dark ? 0.40 : 0.12) } // overlay.scrim
    var chalkOnSignal: Color { Theme.onAccent }             // primaryButton.label

    // rail（始终深墨）
    var railTop: Color { Theme.railTop }
    var railBottom: Color { Theme.railBottom }
    var railText: Color { Theme.railText }
    var railTextSecondary: Color { Theme.railTextSecondary }
    var railTextMuted: Color { Theme.railTextMuted }
    var railTextTertiary: Color { Theme.railTextTertiary }
    var railField: Color { Theme.railField }
    var railHover: Color { Theme.railHover }
    var railSelection: Color { Theme.railSelection }
    var railHairline: Color { Theme.railHairline }
    var railVerified: Color { Color(hex: 0x6AD8B3) }
    var railDanger: Color { Color(hex: 0xFF7D88) }
    var railWarning: Color { Color(hex: 0xFFA07A) }
}

extension Font {
    /// 系统标题
    static func display(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
    /// 圆体：只做版本号、统计数字等“数字主角”
    static func data(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
    /// 等宽：只做路径、ID、日志
    static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
    /// 其余正文：系统无衬线
    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

struct Hairline: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Rectangle()
            .fill(Palette(scheme: scheme).line)
            .frame(height: 1)
    }
}

/// 纸感面板：纯色表面 + 1px hairline + 两层极轻阴影（不用玻璃做大背景）
struct PanelSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var radius: CGFloat = Theme.radiusPanel
    var fill: Color?

    func body(content: Content) -> some View {
        let p = Palette(scheme: scheme)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(shape.fill(fill ?? p.paperRaised))
            .overlay(shape.strokeBorder(p.line, lineWidth: 1))
            .clipShape(shape)
            .shadow(color: Color.black.opacity(scheme == .dark ? 0.28 : 0.045), radius: 16, x: 0, y: 8)
            .shadow(color: Color.black.opacity(scheme == .dark ? 0.20 : 0.025), radius: 2, x: 0, y: 1)
    }
}

extension View {
    func panelSurface(radius: CGFloat = Theme.radiusPanel, fill: Color? = nil) -> some View {
        modifier(PanelSurface(radius: radius, fill: fill))
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme
    var enabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        Renderer(configuration: configuration, scheme: scheme, enabled: enabled)
    }

    /// 渲染必须放进独立 View 才能读到按钮自身的 `.disabled()` 状态。
    private struct Renderer: View {
        let configuration: Configuration
        let scheme: ColorScheme
        let enabled: Bool
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        private var active: Bool { enabled && isEnabled }

        var body: some View {
            let p = Palette(scheme: scheme)
            let shape = RoundedRectangle(cornerRadius: Theme.radiusField, style: .continuous)
            configuration.label
                .font(.body(13.5, weight: .semibold))
                .foregroundStyle(active ? p.chalkOnSignal : p.inkSoft)
                .padding(.horizontal, 18)
                .frame(height: 34)
                .background(
                    Group {
                        if active {
                            shape.fill(Theme.primaryGradient)
                                .shadow(color: Theme.accent.opacity(0.28), radius: 8, x: 0, y: 3)
                        } else {
                            shape.fill(Theme.buttonDisabledFill)
                                .overlay(shape.strokeBorder(Theme.buttonDisabledStroke, lineWidth: 1))
                        }
                    }
                )
                .opacity(active && configuration.isPressed ? 0.88 : 1)
                .scaleEffect(active && configuration.isPressed && !reduceMotion ? 0.96 : 1)
                .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.75),
                           value: configuration.isPressed)
        }
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        Renderer(configuration: configuration, scheme: scheme)
    }

    private struct Renderer: View {
        let configuration: Configuration
        let scheme: ColorScheme
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let p = Palette(scheme: scheme)
            let shape = RoundedRectangle(cornerRadius: Theme.radiusField, style: .continuous)
            configuration.label
                .font(.body(13, weight: .semibold))
                .foregroundStyle(isEnabled ? p.ink : p.inkSoft)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(
                    shape.fill(p.card)
                        .overlay(shape.strokeBorder(p.borderControl.opacity(isEnabled ? 1 : 0.55), lineWidth: 1))
                )
                .opacity(isEnabled && configuration.isPressed ? 0.80 : 1)
                .scaleEffect(isEnabled && configuration.isPressed && !reduceMotion ? 0.96 : 1)
                .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.75),
                           value: configuration.isPressed)
        }
    }
}

struct WindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            if !window.styleMask.contains(.fullSizeContentView) {
                window.styleMask.insert(.fullSizeContentView)
            }
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isMovableByWindowBackground = true
            window.backgroundColor = .clear
            window.tabbingMode = .disallowed
            window.standardWindowButton(.closeButton)?.isHidden = false
            window.standardWindowButton(.miniaturizeButton)?.isHidden = false
            window.standardWindowButton(.zoomButton)?.isHidden = false
        }
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct WindowDragSurface: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        let view = DragView()
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class DragView: NSView {
        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }
}
