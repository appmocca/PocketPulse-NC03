import SwiftUI
import UIKit

/// System-adaptive Light/Dark Liquid Glass color and rim token palette for iOS
public enum GlissePalette {
    // MARK: - Explicit isDark Helpers

    public static func fill(isDark: Bool) -> Color {
        isDark
            ? Color(red: 10.0 / 255.0, green: 132.0 / 255.0, blue: 255.0 / 255.0) // #0A84FF
            : Color(red: 0.0 / 255.0, green: 102.0 / 255.0, blue: 229.0 / 255.0)  // #0066E5
    }

    public static func fillDeep(isDark: Bool) -> Color {
        isDark
            ? Color(red: 0.0 / 255.0, green: 102.0 / 255.0, blue: 214.0 / 255.0)
            : Color(red: 0.0 / 255.0, green: 80.0 / 255.0, blue: 192.0 / 255.0)
    }

    public static func cyan(isDark: Bool) -> Color {
        isDark
            ? Color(red: 41.0 / 255.0, green: 184.0 / 255.0, blue: 255.0 / 255.0) // #29B8FF
            : Color(red: 0.0 / 255.0, green: 112.0 / 255.0, blue: 184.0 / 255.0)  // #0070B8
    }

    public static func indigo(isDark: Bool) -> Color {
        isDark
            ? Color(red: 110.0 / 255.0, green: 120.0 / 255.0, blue: 255.0 / 255.0) // #6E78FF
            : Color(red: 67.0 / 255.0, green: 56.0 / 255.0, blue: 202.0 / 255.0)   // #4338CA
    }

    public static func onGreen(isDark: Bool) -> Color {
        isDark
            ? Color(red: 48.0 / 255.0, green: 209.0 / 255.0, blue: 88.0 / 255.0)  // #30D158
            : Color(red: 21.0 / 255.0, green: 128.0 / 255.0, blue: 61.0 / 255.0)  // #15803D
    }

    public static func warning(isDark: Bool) -> Color {
        isDark
            ? Color(red: 255.0 / 255.0, green: 159.0 / 255.0, blue: 10.0 / 255.0) // #FF9F0A
            : Color(red: 194.0 / 255.0, green: 103.0 / 255.0, blue: 0.0 / 255.0)  // #C26700
    }

    public static func destructive(isDark: Bool) -> Color {
        isDark
            ? Color(red: 255.0 / 255.0, green: 69.0 / 255.0, blue: 58.0 / 255.0)  // #FF453A
            : Color(red: 217.0 / 255.0, green: 45.0 / 255.0, blue: 32.0 / 255.0)  // #D92D20
    }

    public static func mint(isDark: Bool) -> Color {
        isDark
            ? Color(red: 56.0 / 255.0, green: 217.0 / 255.0, blue: 185.0 / 255.0)
            : Color(red: 13.0 / 255.0, green: 138.0 / 255.0, blue: 124.0 / 255.0)
    }

    public static func cardBaseFill(isDark: Bool) -> Color {
        isDark ? Color.white.opacity(0.065) : Color.white.opacity(0.80)
    }

    public static func subtleSurface(isDark: Bool) -> Color {
        isDark
            ? Color.white.opacity(0.055)
            : Color(red: 30.0 / 255.0, green: 41.0 / 255.0, blue: 59.0 / 255.0).opacity(0.045)
    }

    public static func subtleBorder(isDark: Bool) -> Color {
        isDark
            ? Color.white.opacity(0.16)
            : Color(red: 30.0 / 255.0, green: 41.0 / 255.0, blue: 59.0 / 255.0).opacity(0.12)
    }

    public static func activeLensFill(isDark: Bool) -> Color {
        isDark ? Color.white.opacity(0.18) : Color.white.opacity(0.94)
    }

    public static func glassPillFill(isDark: Bool) -> Color {
        isDark
            ? Color.white.opacity(0.085)
            : Color(red: 30.0 / 255.0, green: 41.0 / 255.0, blue: 59.0 / 255.0).opacity(0.06)
    }

    public static func rimColors(isDark: Bool) -> [Color] {
        if isDark {
            return [
                Color.white.opacity(0.26),
                Color.white.opacity(0.16),
                Color.white.opacity(0.16)
            ]
        } else {
            return [
                Color.white.opacity(0.95),
                Color(red: 30.0 / 255.0, green: 41.0 / 255.0, blue: 59.0 / 255.0).opacity(0.12),
                Color(red: 30.0 / 255.0, green: 41.0 / 255.0, blue: 59.0 / 255.0).opacity(0.12)
            ]
        }
    }

    public static func rimGradient(isDark: Bool) -> LinearGradient {
        LinearGradient(
            colors: rimColors(isDark: isDark),
            startPoint: .top,
            endPoint: .bottom
        )
    }

    public static func cardShadowColor(isDark: Bool) -> Color {
        isDark
            ? Color.black.opacity(0.24)
            : Color(red: 15.0 / 255.0, green: 23.0 / 255.0, blue: 42.0 / 255.0).opacity(0.07)
    }

    // MARK: - Dynamic Appearance-Adaptive Static Constants

    public static var fill: Color {
        dynamicColor(
            dark: UIColor(red: 10.0 / 255.0, green: 132.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0),
            light: UIColor(red: 0.0 / 255.0, green: 102.0 / 255.0, blue: 229.0 / 255.0, alpha: 1.0)
        )
    }

    public static var fillDeep: Color {
        dynamicColor(
            dark: UIColor(red: 0.0 / 255.0, green: 102.0 / 255.0, blue: 214.0 / 255.0, alpha: 1.0),
            light: UIColor(red: 0.0 / 255.0, green: 80.0 / 255.0, blue: 192.0 / 255.0, alpha: 1.0)
        )
    }

    public static var cyan: Color {
        dynamicColor(
            dark: UIColor(red: 41.0 / 255.0, green: 184.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0),
            light: UIColor(red: 0.0 / 255.0, green: 112.0 / 255.0, blue: 184.0 / 255.0, alpha: 1.0)
        )
    }

    public static var indigo: Color {
        dynamicColor(
            dark: UIColor(red: 110.0 / 255.0, green: 120.0 / 255.0, blue: 255.0 / 255.0, alpha: 1.0),
            light: UIColor(red: 67.0 / 255.0, green: 56.0 / 255.0, blue: 202.0 / 255.0, alpha: 1.0)
        )
    }

    public static var onGreen: Color {
        dynamicColor(
            dark: UIColor(red: 48.0 / 255.0, green: 209.0 / 255.0, blue: 88.0 / 255.0, alpha: 1.0),
            light: UIColor(red: 21.0 / 255.0, green: 128.0 / 255.0, blue: 61.0 / 255.0, alpha: 1.0)
        )
    }

    public static var warning: Color {
        dynamicColor(
            dark: UIColor(red: 255.0 / 255.0, green: 159.0 / 255.0, blue: 10.0 / 255.0, alpha: 1.0),
            light: UIColor(red: 194.0 / 255.0, green: 103.0 / 255.0, blue: 0.0 / 255.0, alpha: 1.0)
        )
    }

    public static var destructive: Color {
        dynamicColor(
            dark: UIColor(red: 255.0 / 255.0, green: 69.0 / 255.0, blue: 58.0 / 255.0, alpha: 1.0),
            light: UIColor(red: 217.0 / 255.0, green: 45.0 / 255.0, blue: 32.0 / 255.0, alpha: 1.0)
        )
    }

    public static var mint: Color {
        dynamicColor(
            dark: UIColor(red: 56.0 / 255.0, green: 217.0 / 255.0, blue: 185.0 / 255.0, alpha: 1.0),
            light: UIColor(red: 13.0 / 255.0, green: 138.0 / 255.0, blue: 124.0 / 255.0, alpha: 1.0)
        )
    }

    public static var subtleBorder: Color {
        dynamicColor(
            dark: UIColor.white.withAlphaComponent(0.16),
            light: UIColor(red: 30.0 / 255.0, green: 41.0 / 255.0, blue: 59.0 / 255.0, alpha: 0.12)
        )
    }

    public static var subtleSurface: Color {
        dynamicColor(
            dark: UIColor.white.withAlphaComponent(0.055),
            light: UIColor(red: 30.0 / 255.0, green: 41.0 / 255.0, blue: 59.0 / 255.0, alpha: 0.045)
        )
    }

    public static var activeLensFill: Color {
        dynamicColor(
            dark: UIColor.white.withAlphaComponent(0.18),
            light: UIColor.white.withAlphaComponent(0.94)
        )
    }

    public static var glassPillFill: Color {
        dynamicColor(
            dark: UIColor.white.withAlphaComponent(0.085),
            light: UIColor(red: 30.0 / 255.0, green: 41.0 / 255.0, blue: 59.0 / 255.0, alpha: 0.06)
        )
    }

    private static func dynamicColor(dark: UIColor, light: UIColor) -> Color {
        Color(uiColor: UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark ? dark : light
        })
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

/// System-adaptive iOS Light/Dark Liquid Glass backdrop
public struct GlisseIOSBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        let isDark = colorScheme == .dark
        let cyan = GlissePalette.cyan(isDark: isDark)
        let indigo = GlissePalette.indigo(isDark: isDark)

        ZStack {
            if isDark {
                LinearGradient(
                    colors: [
                        Color(red: 14.0 / 255.0, green: 21.0 / 255.0, blue: 37.0 / 255.0), // #0E1525
                        Color(red: 9.0 / 255.0, green: 14.0 / 255.0, blue: 24.0 / 255.0)    // #090E18
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 242.0 / 255.0, green: 246.0 / 255.0, blue: 252.0 / 255.0), // #F2F6FC
                        Color(red: 230.0 / 255.0, green: 237.0 / 255.0, blue: 247.0 / 255.0)  // #E6EDF7
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }

            GeometryReader { geo in
                let maxDim = max(geo.size.width, geo.size.height, 420)
                ZStack {
                    RadialGradient(
                        colors: [cyan.opacity(isDark ? 0.14 : 0.09), Color.clear],
                        center: UnitPoint(x: 0.14, y: 0.08),
                        startRadius: 0,
                        endRadius: maxDim * 0.56
                    )
                    RadialGradient(
                        colors: [indigo.opacity(isDark ? 0.12 : 0.07), Color.clear],
                        center: UnitPoint(x: 0.88, y: 0.90),
                        startRadius: 0,
                        endRadius: maxDim * 0.58
                    )
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .allowsHitTesting(false)
            }
        }
        .ignoresSafeArea()
    }
}

/// Groups sibling Liquid Glass elements into a shared native refraction container on iOS 26+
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

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let rim = GlissePalette.rimGradient(isDark: isDark)

        if #available(iOS 26.0, *), !IOSRenderMode.isSnapshotExport {
            let glass: Glass = tint != nil ? .regular.tint(tint!.opacity(isDark ? 0.20 : 0.12)) : .regular
            content
                .padding(padding)
                .background(cardFillLayers(shape: shape, isDark: isDark))
                .glassEffect(glass, in: shape)
                .overlay(
                    shape.strokeBorder(rim, lineWidth: isDark ? 0.65 : 0.85)
                        .allowsHitTesting(false)
                )
                .shadow(color: GlissePalette.cardShadowColor(isDark: isDark), radius: isDark ? 6 : 8, y: isDark ? 2 : 3)
        } else {
            content
                .padding(padding)
                .background(
                    ZStack {
                        if !IOSRenderMode.isSnapshotExport {
                            shape.fill(isDark ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(.regularMaterial))
                        }
                        cardFillLayers(shape: shape, isDark: isDark)
                    }
                )
                .overlay(
                    shape.strokeBorder(rim, lineWidth: isDark ? 0.75 : 0.85)
                        .allowsHitTesting(false)
                )
                .shadow(color: GlissePalette.cardShadowColor(isDark: isDark), radius: isDark ? 6 : 8, y: isDark ? 2 : 3)
        }
    }

    @ViewBuilder
    private func cardFillLayers(shape: RoundedRectangle, isDark: Bool) -> some View {
        ZStack {
            shape.fill(GlissePalette.cardBaseFill(isDark: isDark))
            if let tint {
                shape.fill(tint.opacity(isDark ? 0.09 : 0.07))
            }
            shape.fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(isDark ? 0.08 : 0.65),
                        Color.clear
                    ],
                    startPoint: .top,
                    endPoint: .center
                )
            )
        }
    }
}

private struct GlisseIOSInteractiveSurfaceModifier<S: InsettableShape>: ViewModifier {
    let shape: S
    let tint: Color?

    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        let rim = GlissePalette.rimGradient(isDark: isDark)
        let fallbackFill: Color = {
            if let tint {
                return tint.opacity(isDark ? 0.16 : 0.12)
            }
            return isDark ? Color.white.opacity(0.08) : Color.white.opacity(0.76)
        }()

        if #available(iOS 26.0, *), !IOSRenderMode.isSnapshotExport {
            let glass: Glass = tint != nil
                ? .regular.tint(tint!.opacity(isDark ? 0.24 : 0.14)).interactive()
                : .regular.interactive()
            content
                .background(shape.fill(fallbackFill))
                .glassEffect(glass, in: shape)
                .overlay(
                    shape.strokeBorder(rim, lineWidth: isDark ? 0.6 : 0.75)
                        .allowsHitTesting(false)
                )
                .shadow(color: isDark ? .clear : GlissePalette.cardShadowColor(isDark: false).opacity(0.7), radius: 3, y: 1)
        } else {
            content
                .background(
                    ZStack {
                        if !IOSRenderMode.isSnapshotExport {
                            shape.fill(isDark ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(.regularMaterial))
                        }
                        shape.fill(fallbackFill)
                    }
                )
                .overlay(
                    shape.strokeBorder(rim, lineWidth: isDark ? 0.65 : 0.75)
                        .allowsHitTesting(false)
                )
                .shadow(color: isDark ? .clear : GlissePalette.cardShadowColor(isDark: false).opacity(0.7), radius: 3, y: 1)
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

/// Glisse Segmented Control with spring-animated floating Liquid Glass lens thumb
public struct GlisseIOSSegmentedControl<Item: Hashable & Identifiable>: View {
    public let items: [Item]
    @Binding public var selection: Item
    public let titleProvider: (Item) -> String

    @Namespace private var lensNamespace
    @Environment(\.colorScheme) private var colorScheme

    public init(items: [Item], selection: Binding<Item>, titleProvider: @escaping (Item) -> String) {
        self.items = items
        self._selection = selection
        self.titleProvider = titleProvider
    }

    public var body: some View {
        let isDark = colorScheme == .dark
        let rim = GlissePalette.rimGradient(isDark: isDark)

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
                                    .fill(GlissePalette.activeLensFill(isDark: isDark))
                                    .overlay(
                                        Capsule().strokeBorder(rim, lineWidth: 0.65)
                                    )
                                    .shadow(color: Color.black.opacity(isDark ? 0.18 : 0.08), radius: 4, y: 1)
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

/// Glisse Liquid Pill Switch for iOS
public struct GlisseIOSSwitch: View {
    @Binding public var isOn: Bool
    @Environment(\.colorScheme) private var colorScheme

    public init(isOn: Binding<Bool>) {
        self._isOn = isOn
    }

    public var body: some View {
        let isDark = colorScheme == .dark
        let green = GlissePalette.onGreen(isDark: isDark)

        Button {
            Haptics.tap()
            withAnimation(.spring(response: 0.28, dampingFraction: 0.74)) {
                isOn.toggle()
            }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? green : Color.primary.opacity(isDark ? 0.18 : 0.14))
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                isOn ? Color.white.opacity(0.32) : GlissePalette.subtleBorder(isDark: isDark),
                                lineWidth: 0.65
                            )
                    )
                    .shadow(color: isOn ? green.opacity(0.28) : .clear, radius: 5, y: 1)

                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.white, Color(white: 0.94)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 21, height: 21)
                    .shadow(color: Color.black.opacity(0.20), radius: 2.5, y: 1)
                    .padding(2.5)
            }
            .frame(width: 46, height: 26)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Full-width setting row with GlisseIOSSwitch on trailing edge
public struct GlisseIOSToggleRow: View {
    public let title: String
    public var subtitle: String? = nil
    @Binding public var isOn: Bool

    public init(_ title: String, subtitle: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.subtitle = subtitle
        self._isOn = isOn
    }

    public var body: some View {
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
            GlisseIOSSwitch(isOn: $isOn)
        }
    }
}

/// Compact capsule option strip for 2-6 discrete choices
public struct GlisseIOSOptionStrip<Value: Hashable>: View {
    public let options: [(value: Value, label: String)]
    @Binding public var selection: Value

    @Namespace private var optionNamespace
    @Environment(\.colorScheme) private var colorScheme

    public init(options: [(value: Value, label: String)], selection: Binding<Value>) {
        self.options = options
        self._selection = selection
    }

    public var body: some View {
        let isDark = colorScheme == .dark
        let fillColor = GlissePalette.fill(isDark: isDark)
        let cyanColor = GlissePalette.cyan(isDark: isDark)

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
                        .foregroundStyle(isSelected ? (isDark ? Color.primary : fillColor) : Color.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 8.5)
                        .padding(.vertical, 6)
                        .contentShape(Capsule())
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(fillColor.opacity(isDark ? 0.28 : 0.14))
                                    .overlay(
                                        Capsule().strokeBorder(cyanColor.opacity(0.60), lineWidth: 0.7)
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

/// Glisse Pill Button with filled, glass, and destructive variants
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

    @Environment(\.colorScheme) private var colorScheme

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
        let isDark = colorScheme == .dark

        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 6) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(variant == .filled ? .white : GlissePalette.cyan(isDark: isDark))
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
            .foregroundStyle(foregroundColor(isDark: isDark))
            .background(backgroundView(isDark: isDark))
            .clipShape(Capsule())
            .overlay(
                Capsule().strokeBorder(borderColor(isDark: isDark), lineWidth: 0.75)
            )
        }
        .buttonStyle(GlissePressButtonStyle())
        .disabled(disabled || isLoading)
        .opacity(disabled ? 0.5 : 1.0)
    }

    private func foregroundColor(isDark: Bool) -> Color {
        switch variant {
        case .filled:      return .white
        case .destructive: return GlissePalette.destructive(isDark: isDark)
        case .glass:       return .primary
        }
    }

    @ViewBuilder
    private func backgroundView(isDark: Bool) -> some View {
        switch variant {
        case .filled:
            Capsule().fill(
                LinearGradient(
                    colors: [GlissePalette.fill(isDark: isDark), GlissePalette.fillDeep(isDark: isDark)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        case .destructive:
            Capsule().fill(GlissePalette.destructive(isDark: isDark).opacity(isDark ? 0.18 : 0.12))
        case .glass:
            Capsule().fill(GlissePalette.glassPillFill(isDark: isDark))
        }
    }

    private func borderColor(isDark: Bool) -> Color {
        switch variant {
        case .filled:      return Color.white.opacity(0.28)
        case .destructive: return GlissePalette.destructive(isDark: isDark).opacity(0.45)
        case .glass:       return GlissePalette.subtleBorder(isDark: isDark)
        }
    }
}

/// Tactile spring scale button style for Liquid Glass controls
public struct GlissePressButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

/// Glisse Capsule Glass Progress Bar with luminous gradient fill
public struct GlisseIOSProgressBar: View {
    public let value: Double
    public var startColor: Color? = nil
    public var endColor: Color? = nil

    @Environment(\.colorScheme) private var colorScheme

    public init(value: Double, startColor: Color? = nil, endColor: Color? = nil) {
        self.value = min(1.0, max(0.0, value))
        self.startColor = startColor
        self.endColor = endColor
    }

    public var body: some View {
        let isDark = colorScheme == .dark
        let sColor = startColor ?? GlissePalette.cyan(isDark: isDark)
        let eColor = endColor ?? GlissePalette.fill(isDark: isDark)

        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let fillW = value > 0 ? max(8, w * CGFloat(value)) : 0
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(isDark ? 0.12 : 0.08))
                    .overlay(
                        Capsule().strokeBorder(GlissePalette.subtleBorder(isDark: isDark), lineWidth: 0.5)
                    )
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
                        .shadow(color: sColor.opacity(isDark ? 0.35 : 0.22), radius: 4)
                }
            }
        }
        .frame(height: 8)
    }
}

/// Selectable Liquid Glass chip for 5G NR / 4G LTE band locking
public struct GlisseIOSChoiceChip: View {
    public let label: String
    public let isSelected: Bool
    public var tint: Color? = nil
    public let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    public init(label: String, isSelected: Bool, tint: Color? = nil, action: @escaping () -> Void) {
        self.label = label
        self.isSelected = isSelected
        self.tint = tint
        self.action = action
    }

    public var body: some View {
        let isDark = colorScheme == .dark
        let activeTint = tint ?? GlissePalette.cyan(isDark: isDark)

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
