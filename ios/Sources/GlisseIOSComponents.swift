import SwiftUI
import UIKit

@MainActor
public final class GlisseThemeStore: ObservableObject {
    public static let shared = GlisseThemeStore()
    nonisolated(unsafe) fileprivate static var activeThemeStorage: AppTheme = .liquidGlass

    @Published public var theme: AppTheme {
        didSet {
            Self.activeThemeStorage = theme
        }
    }

    private init() {
        if let raw = UserDefaults.standard.string(forKey: "appTheme_v18"),
           let saved = AppTheme(rawValue: raw) {
            self.theme = saved
            Self.activeThemeStorage = saved
        } else {
            self.theme = .liquidGlass
            Self.activeThemeStorage = .liquidGlass
        }
    }
}

public struct GlisseThemeTokens {
    public let fill: Color
    public let fillDeep: Color
    public let onGreen: Color
    public let destructive: Color
    public let cyan: Color
    public let indigo: Color
    public let mint: Color
    public let rimColors: [Color]
    public let subtleBorder: Color
    public let subtleSurface: Color
    public let activeLensFill: Color
    public let glassPillFill: Color
    public let isLight: Bool

    public static func forTheme(_ theme: AppTheme) -> GlisseThemeTokens {
        switch theme {
        case .liquidGlass:
            return GlisseThemeTokens(
                fill: Color(red: 0.0, green: 0.569, blue: 1.0),
                fillDeep: Color(red: 0.0, green: 0.45, blue: 0.92),
                onGreen: Color(red: 0.188, green: 0.820, blue: 0.345),
                destructive: Color(red: 1.0, green: 0.259, blue: 0.271),
                cyan: Color(red: 0.16, green: 0.78, blue: 1.0),
                indigo: Color(red: 0.42, green: 0.46, blue: 1.0),
                mint: Color.mint,
                rimColors: [
                    Color.white.opacity(0.32),
                    Color.white.opacity(0.08),
                    Color.white.opacity(0.16)
                ],
                subtleBorder: Color.white.opacity(0.14),
                subtleSurface: Color.primary.opacity(0.06),
                activeLensFill: Color.white.opacity(0.18),
                glassPillFill: Color.white.opacity(0.09),
                isLight: false
            )
        case .titaniumAmber:
            return GlisseThemeTokens(
                fill: Color(red: 0.94, green: 0.43, blue: 0.12),
                fillDeep: Color(red: 0.76, green: 0.29, blue: 0.06),
                onGreen: Color(red: 0.204, green: 0.827, blue: 0.600),
                destructive: Color(red: 1.0, green: 0.271, blue: 0.227),
                cyan: Color(red: 1.0, green: 0.64, blue: 0.14),
                indigo: Color(red: 0.91, green: 0.73, blue: 0.42),
                mint: Color(red: 0.96, green: 0.62, blue: 0.04),
                rimColors: [
                    Color(red: 1.0, green: 0.88, blue: 0.62).opacity(0.32),
                    Color.white.opacity(0.06),
                    Color(red: 1.0, green: 0.68, blue: 0.30).opacity(0.16)
                ],
                subtleBorder: Color(red: 1.0, green: 0.84, blue: 0.56).opacity(0.16),
                subtleSurface: Color(red: 0.20, green: 0.17, blue: 0.14).opacity(0.45),
                activeLensFill: Color(red: 1.0, green: 0.68, blue: 0.24).opacity(0.22),
                glassPillFill: Color(red: 1.0, green: 0.90, blue: 0.75).opacity(0.09),
                isLight: false
            )
        case .daylightPorcelain:
            return GlisseThemeTokens(
                fill: Color(red: 0.0, green: 0.40, blue: 1.0),
                fillDeep: Color(red: 0.0, green: 0.30, blue: 0.86),
                onGreen: Color(red: 0.086, green: 0.639, blue: 0.290),
                destructive: Color(red: 0.863, green: 0.149, blue: 0.149),
                cyan: Color(red: 0.01, green: 0.52, blue: 0.78),
                indigo: Color(red: 0.31, green: 0.27, blue: 0.90),
                mint: Color(red: 0.05, green: 0.58, blue: 0.53),
                rimColors: [
                    Color.white.opacity(0.92),
                    Color(red: 0.45, green: 0.56, blue: 0.72).opacity(0.22),
                    Color.white.opacity(0.65)
                ],
                subtleBorder: Color(red: 0.38, green: 0.49, blue: 0.64).opacity(0.20),
                subtleSurface: Color(red: 0.08, green: 0.16, blue: 0.28).opacity(0.05),
                activeLensFill: Color.white.opacity(0.92),
                glassPillFill: Color(red: 0.08, green: 0.16, blue: 0.28).opacity(0.07),
                isLight: true
            )
        }
    }
}

public enum GlissePalette {
    public static var currentTheme: AppTheme { GlisseThemeStore.activeThemeStorage }
    public static var tokens: GlisseThemeTokens { GlisseThemeTokens.forTheme(currentTheme) }

    public static var fill: Color { tokens.fill }
    public static var fillDeep: Color { tokens.fillDeep }
    public static var onGreen: Color { tokens.onGreen }
    public static var destructive: Color { tokens.destructive }
    public static var cyan: Color { tokens.cyan }
    public static var indigo: Color { tokens.indigo }
    public static var mint: Color { tokens.mint }
    public static var subtleBorder: Color { tokens.subtleBorder }
    public static var subtleSurface: Color { tokens.subtleSurface }
    public static var isLight: Bool { tokens.isLight }

    public static var rimGradient: LinearGradient {
        LinearGradient(
            colors: tokens.rimColors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

public enum IOSRenderMode {
    @MainActor public static var isSnapshotExport: Bool = false
}

public enum Haptics {
    @MainActor public static func tap() {
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.impactOccurred()
    }
}

public struct GlisseIOSBackdrop: View {
    @ObservedObject private var themeStore = GlisseThemeStore.shared

    public init() {}

    public var body: some View {
        let tokens = GlisseThemeTokens.forTheme(themeStore.theme)
        let bgColors: [Color] = {
            switch themeStore.theme {
            case .liquidGlass:
                return [
                    Color(red: 0.039, green: 0.059, blue: 0.114),
                    Color(red: 0.055, green: 0.088, blue: 0.155),
                    Color(red: 0.031, green: 0.047, blue: 0.094)
                ]
            case .titaniumAmber:
                return [
                    Color(red: 0.095, green: 0.085, blue: 0.076),
                    Color(red: 0.115, green: 0.100, blue: 0.088),
                    Color(red: 0.062, green: 0.055, blue: 0.049)
                ]
            case .daylightPorcelain:
                return [
                    Color(red: 0.945, green: 0.965, blue: 0.988),
                    Color(red: 0.918, green: 0.945, blue: 0.978),
                    Color(red: 0.892, green: 0.926, blue: 0.968)
                ]
            }
        }()
        ZStack {
            LinearGradient(
                colors: bgColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            GeometryReader { geo in
                let maxDim = max(geo.size.width, geo.size.height, 420)
                ZStack {
                    RadialGradient(
                        colors: [tokens.cyan.opacity(tokens.isLight ? 0.13 : 0.18), Color.clear],
                        center: UnitPoint(x: 0.15, y: 0.10),
                        startRadius: 0,
                        endRadius: maxDim * 0.55
                    )
                    RadialGradient(
                        colors: [tokens.indigo.opacity(tokens.isLight ? 0.09 : 0.16), Color.clear],
                        center: UnitPoint(x: 0.88, y: 0.88),
                        startRadius: 0,
                        endRadius: maxDim * 0.58
                    )
                    RadialGradient(
                        colors: [tokens.mint.opacity(0.07), Color.clear],
                        center: UnitPoint(x: 0.80, y: 0.44),
                        startRadius: 0,
                        endRadius: maxDim * 0.42
                    )
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .allowsHitTesting(false)
            }
        }
        .ignoresSafeArea()
    }
}

public struct GlisseIOSContainer<Content: View>: View {
    private let spacing: CGFloat
    private let content: Content

    public init(spacing: CGFloat = 12, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        if #available(iOS 26.0, *), !IOSRenderMode.isSnapshotExport {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

private struct GlisseIOSCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let padding: CGFloat
    let tint: Color?

    @ObservedObject private var themeStore = GlisseThemeStore.shared

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let tokens = GlisseThemeTokens.forTheme(themeStore.theme)
        let rim = LinearGradient(colors: tokens.rimColors, startPoint: .topLeading, endPoint: .bottomTrailing)

        if themeStore.theme == .daylightPorcelain {
            content
                .padding(padding)
                .background(
                    ZStack {
                        if IOSRenderMode.isSnapshotExport {
                            shape.fill(Color.white.opacity(0.84))
                        } else {
                            shape.fill(.regularMaterial)
                            shape.fill(Color.white.opacity(0.56))
                        }
                        if let tint {
                            shape.fill(tint.opacity(0.08))
                        }
                        shape.fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.70), Color.clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                    }
                )
                .overlay(
                    shape.strokeBorder(rim, lineWidth: 0.85)
                        .allowsHitTesting(false)
                )
                .shadow(color: Color(red: 0.06, green: 0.14, blue: 0.28).opacity(0.07), radius: 8, y: 3)
        } else if #available(iOS 26.0, *), !IOSRenderMode.isSnapshotExport, themeStore.theme == .liquidGlass {
            let glass: Glass = tint != nil ? .regular.tint(tint!.opacity(0.22)) : .regular
            content
                .padding(padding)
                .glassEffect(glass, in: shape)
                .overlay(
                    shape.strokeBorder(rim, lineWidth: 0.55)
                        .allowsHitTesting(false)
                )
        } else {
            let cardBase = themeStore.theme == .titaniumAmber
                ? Color(red: 0.16, green: 0.14, blue: 0.12).opacity(IOSRenderMode.isSnapshotExport ? 0.82 : 0.62)
                : Color.white.opacity(0.07)
            content
                .padding(padding)
                .background(
                    ZStack {
                        if IOSRenderMode.isSnapshotExport || themeStore.theme == .titaniumAmber {
                            shape.fill(cardBase)
                        } else {
                            shape.fill(.ultraThinMaterial)
                        }
                        if let tint {
                            shape.fill(tint.opacity(0.11))
                        }
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    themeStore.theme == .titaniumAmber
                                        ? Color(red: 1.0, green: 0.90, blue: 0.72).opacity(0.07)
                                        : Color.white.opacity(0.08),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                    }
                )
                .overlay(
                    shape.strokeBorder(rim, lineWidth: 0.7)
                        .allowsHitTesting(false)
                )
        }
    }
}

private struct GlisseIOSInteractiveSurfaceModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    let tint: Color?

    @ObservedObject private var themeStore = GlisseThemeStore.shared

    func body(content: Content) -> some View {
        let tokens = GlisseThemeTokens.forTheme(themeStore.theme)
        let rim = LinearGradient(colors: tokens.rimColors, startPoint: .topLeading, endPoint: .bottomTrailing)

        if themeStore.theme == .daylightPorcelain {
            content
                .background(shape.fill(tint?.opacity(0.13) ?? Color.white.opacity(0.76)))
                .overlay(
                    shape.strokeBorder(rim, lineWidth: 0.75)
                        .allowsHitTesting(false)
                )
        } else if #available(iOS 26.0, *), !IOSRenderMode.isSnapshotExport, themeStore.theme == .liquidGlass {
            let glass: Glass = tint != nil ? .regular.tint(tint!.opacity(0.26)).interactive() : .regular.interactive()
            content
                .glassEffect(glass, in: shape)
                .overlay(
                    shape.strokeBorder(rim, lineWidth: 0.55)
                        .allowsHitTesting(false)
                )
        } else {
            let neutralFill = themeStore.theme == .titaniumAmber
                ? Color(red: 1.0, green: 0.88, blue: 0.72).opacity(0.08)
                : Color.white.opacity(0.08)
            content
                .background(shape.fill(tint?.opacity(0.18) ?? neutralFill))
                .overlay(
                    shape.strokeBorder(rim, lineWidth: 0.65)
                        .allowsHitTesting(false)
                )
        }
    }
}

public extension View {
    func glisseIOSCard(cornerRadius: CGFloat = 18, padding: CGFloat = 14, tint: Color? = nil) -> some View {
        modifier(GlisseIOSCardModifier(cornerRadius: cornerRadius, padding: padding, tint: tint))
    }

    func glisseInteractiveSurface<S: InsettableShape>(in shape: S, tint: Color? = nil) -> some View {
        modifier(GlisseIOSInteractiveSurfaceModifier(shape: shape, tint: tint))
    }
}

public struct GlisseIOSSegmentedControl<Item: Hashable & Identifiable>: View {
    public let items: [Item]
    @Binding public var selection: Item
    public let titleProvider: (Item) -> String

    @Namespace private var lensNamespace
    @ObservedObject private var themeStore = GlisseThemeStore.shared

    public init(items: [Item], selection: Binding<Item>, titleProvider: @escaping (Item) -> String) {
        self.items = items
        self._selection = selection
        self.titleProvider = titleProvider
    }

    public var body: some View {
        let tokens = GlisseThemeTokens.forTheme(themeStore.theme)
        let rim = LinearGradient(colors: tokens.rimColors, startPoint: .topLeading, endPoint: .bottomTrailing)
        HStack(spacing: 4) {
            ForEach(items) { item in
                let isSelected = item == selection
                Button {
                    Haptics.tap()
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        selection = item
                    }
                } label: {
                    Text(titleProvider(item))
                        .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8.5)
                        .padding(.horizontal, 6)
                        .contentShape(Capsule())
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(tokens.activeLensFill)
                                    .overlay(
                                        Capsule().strokeBorder(rim, lineWidth: 0.65)
                                    )
                                    .matchedGeometryEffect(id: "glisseIOSSegLens", in: lensNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .glisseInteractiveSurface(in: Capsule())
    }
}

public struct GlisseIOSOptionStrip<Value: Hashable>: View {
    public let options: [(value: Value, label: String)]
    @Binding public var selection: Value

    @Namespace private var optionNamespace
    @ObservedObject private var themeStore = GlisseThemeStore.shared

    public init(options: [(value: Value, label: String)], selection: Binding<Value>) {
        self.options = options
        self._selection = selection
    }

    public var body: some View {
        let tokens = GlisseThemeTokens.forTheme(themeStore.theme)
        HStack(spacing: 3) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, opt in
                let isSelected = opt.value == selection
                Button {
                    Haptics.tap()
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.78)) {
                        selection = opt.value
                    }
                } label: {
                    Text(opt.label)
                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? (tokens.isLight ? tokens.fill : Color.primary) : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 8.5)
                        .padding(.vertical, 6)
                        .contentShape(Capsule())
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(tokens.fill.opacity(tokens.isLight ? 0.14 : 0.32))
                                    .overlay(
                                        Capsule().strokeBorder(tokens.cyan.opacity(0.6), lineWidth: 0.7)
                                    )
                                    .matchedGeometryEffect(id: "glisseIOSOptThumb", in: optionNamespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .glisseInteractiveSurface(in: Capsule())
    }
}

public struct GlisseIOSToggleRow: View {
    public let title: String
    public var subtitle: String? = nil
    @Binding public var isOn: Bool
    @ObservedObject private var themeStore = GlisseThemeStore.shared

    public init(_ title: String, subtitle: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
    }

    public var body: some View {
        let tokens = GlisseThemeTokens.forTheme(themeStore.theme)
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2.5) {
                Text(title)
                    .font(.system(size: 13.5, weight: .medium))
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(tokens.onGreen)
        }
    }
}

public struct GlisseIOSPillButton: View {
    public enum Variant {
        case glass
        case filled
        case destructive
    }

    public let title: String
    public var icon: String? = nil
    public var variant: Variant = .glass
    public var isLoading: Bool = false
    public var disabled: Bool = false
    public let action: () -> Void

    @ObservedObject private var themeStore = GlisseThemeStore.shared

    public init(
        _ title: String,
        icon: String? = nil,
        variant: Variant = .glass,
        isLoading: Bool = false,
        disabled: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.icon = icon
        self.variant = variant
        self.isLoading = isLoading
        self.disabled = disabled
        self.action = action
    }

    public var body: some View {
        let tokens = GlisseThemeTokens.forTheme(themeStore.theme)
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 6) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                } else if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(foregroundColor(tokens))
            .background(backgroundView(tokens))
            .clipShape(Capsule())
            .overlay(
                Capsule().strokeBorder(borderColor(tokens), lineWidth: 0.75)
            )
        }
        .buttonStyle(.plain)
        .disabled(disabled || isLoading)
        .opacity(disabled ? 0.5 : 1.0)
    }

    private func foregroundColor(_ tokens: GlisseThemeTokens) -> Color {
        switch variant {
        case .filled:      return .white
        case .destructive: return tokens.destructive
        case .glass:       return .primary
        }
    }

    @ViewBuilder
    private func backgroundView(_ tokens: GlisseThemeTokens) -> some View {
        switch variant {
        case .filled:
            Capsule().fill(
                LinearGradient(
                    colors: [tokens.fill, tokens.fillDeep],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        case .destructive:
            Capsule().fill(tokens.destructive.opacity(tokens.isLight ? 0.12 : 0.18))
        case .glass:
            Capsule().fill(tokens.glassPillFill)
        }
    }

    private func borderColor(_ tokens: GlisseThemeTokens) -> Color {
        switch variant {
        case .filled:      return Color.white.opacity(0.28)
        case .destructive: return tokens.destructive.opacity(0.45)
        case .glass:       return tokens.subtleBorder
        }
    }
}

public struct GlisseIOSProgressBar: View {
    public let value: Double
    public var startColor: Color? = nil
    public var endColor: Color? = nil

    @ObservedObject private var themeStore = GlisseThemeStore.shared

    public init(value: Double, startColor: Color? = nil, endColor: Color? = nil) {
        self.value = min(1.0, max(0.0, value))
        self.startColor = startColor
        self.endColor = endColor
    }

    public var body: some View {
        let tokens = GlisseThemeTokens.forTheme(themeStore.theme)
        let sColor = startColor ?? tokens.cyan
        let eColor = endColor ?? tokens.fill
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let fillW = value > 0 ? max(8, w * CGFloat(value)) : 0
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.12))
                if fillW > 0 {
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [sColor, eColor],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: min(w, fillW))
                }
            }
        }
        .frame(height: 8)
    }
}

public struct GlisseIOSChoiceChip: View {
    public let label: String
    public let isSelected: Bool
    public var tint: Color? = nil
    public let action: () -> Void

    @ObservedObject private var themeStore = GlisseThemeStore.shared

    public init(label: String, isSelected: Bool, tint: Color? = nil, action: @escaping () -> Void) {
        self.label = label
        self.isSelected = isSelected
        self.tint = tint
        self.action = action
    }

    public var body: some View {
        let tokens = GlisseThemeTokens.forTheme(themeStore.theme)
        let activeTint = tint ?? tokens.cyan
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(label)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8.5)
                .foregroundStyle(isSelected ? activeTint : Color.primary)
                .glisseInteractiveSurface(
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous),
                    tint: isSelected ? activeTint : nil
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(isSelected ? activeTint.opacity(0.88) : Color.clear, lineWidth: 1.1)
                        .allowsHitTesting(false)
                )
        }
        .buttonStyle(.plain)
    }
}
