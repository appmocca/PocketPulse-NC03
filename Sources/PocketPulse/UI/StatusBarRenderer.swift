import AppKit

public enum StatusBarRenderer {
    public static func renderMenuBarImage(
        networkBadge: String,
        signalLevel: Int,
        isConnected: Bool,
        sparklineSamples: [SpeedSample],
        uploadBps: Double,
        downloadBps: Double,
        densityMode: MenuBarDensityMode = .compact,
        isDarkMenuBar: Bool = true
    ) -> NSImage {
        let totalWidth: CGFloat = {
            if !isConnected {
                return densityMode == .ultraCompact ? 38.0 : 52.0
            }
            switch densityMode {
            case .ultraCompact: return 48.0
            case .compact:      return 82.0
            case .full:         return 108.0
            }
        }()
        let height: CGFloat = 22.0
        let size = NSSize(width: totalWidth, height: height)

        let image = NSImage(size: size, flipped: false) { _ in
            let primaryColor = isDarkMenuBar ? NSColor.white : NSColor.black
            let secondaryColor = primaryColor.withAlphaComponent(0.76)

            if !isConnected {
                let mutedBarColor = primaryColor.withAlphaComponent(0.24)
                let slashColor = NSColor.systemOrange.withAlphaComponent(0.95)
                let labelColor = primaryColor.withAlphaComponent(0.84)

                // Dimmed 4-bar signal glyph with diagonal orange slash
                for i in 0..<4 {
                    let barH = CGFloat(3.0 + Double(i) * 1.8)
                    let barRect = NSRect(x: CGFloat(1.5 + Double(i) * 3.2), y: 6.6, width: 2.2, height: barH)
                    mutedBarColor.setFill()
                    NSBezierPath(roundedRect: barRect, xRadius: 0.7, yRadius: 0.7).fill()
                }
                let slash = NSBezierPath()
                slash.move(to: NSPoint(x: 1.0, y: 5.8))
                slash.line(to: NSPoint(x: 14.0, y: 16.2))
                slash.lineWidth = 1.35
                slash.lineCapStyle = .round
                slashColor.setStroke()
                slash.stroke()

                let offText = "OFF"
                let fontSize: CGFloat = (densityMode == .ultraCompact) ? 8.2 : 9.0
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: fontSize, weight: .bold),
                    .foregroundColor: labelColor
                ]
                let textSize = (offText as NSString).size(withAttributes: attrs)
                let textAreaStart: CGFloat = 15.5
                let textX = textAreaStart + max(0, (totalWidth - textAreaStart - textSize.width) * 0.5)
                let textY = (height - textSize.height) * 0.5
                (offText as NSString).draw(at: NSPoint(x: textX, y: textY), withAttributes: attrs)
                return true
            }

            // Electric blue/cyan for active signal bars and generation badge
            let activeBlue = NSColor(calibratedRed: 0.14, green: 0.70, blue: 1.0, alpha: 1.0)
            let inactiveBarColor = activeBlue.withAlphaComponent(0.22)

            let shortGen: String = {
                if networkBadge.contains("5G") { return "5G" }
                if networkBadge.contains("4G") || networkBadge.contains("LTE") { return "4G" }
                return String(networkBadge.prefix(3))
            }()

            let effectiveBars = max(0, min(4, signalLevel))

            if densityMode == .ultraCompact {
                let badgeAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: 7.0, weight: .heavy),
                    .foregroundColor: activeBlue
                ]
                (shortGen as NSString).draw(at: NSPoint(x: 0.5, y: 11.5), withAttributes: badgeAttrs)

                for i in 0..<4 {
                    let barH = CGFloat(2.8 + Double(i) * 1.9)
                    let barRect = NSRect(x: CGFloat(0.5 + Double(i) * 3.0), y: 2.0, width: 2.2, height: barH)
                    (i < effectiveBars ? activeBlue : inactiveBarColor).setFill()
                    NSBezierPath(roundedRect: barRect, xRadius: 0.7, yRadius: 0.7).fill()
                }

                let cursorX: CGFloat = 14.0
                let upStr = "↑" + ByteFormatter.ultraShortSpeed(uploadBps)
                let downStr = "↓" + ByteFormatter.ultraShortSpeed(downloadBps)
                (upStr as NSString).draw(at: NSPoint(x: cursorX, y: 11.3), withAttributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 7.5, weight: .semibold),
                    .foregroundColor: secondaryColor
                ])
                (downStr as NSString).draw(at: NSPoint(x: cursorX, y: 1.7), withAttributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 7.6, weight: .bold),
                    .foregroundColor: primaryColor
                ])
                return true
            }

            // Compact (82pt) & Full Sparkline (108pt)
            let badgeAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 7.8, weight: .heavy),
                .foregroundColor: activeBlue
            ]
            (shortGen as NSString).draw(at: NSPoint(x: 1.5, y: 11.5), withAttributes: badgeAttrs)

            for i in 0..<4 {
                let barH = CGFloat(3.2 + Double(i) * 2.1)
                let barRect = NSRect(x: CGFloat(1.0 + Double(i) * 4.4), y: 2.0, width: 3.2, height: barH)
                (i < effectiveBars ? activeBlue : inactiveBarColor).setFill()
                NSBezierPath(roundedRect: barRect, xRadius: 1.0, yRadius: 1.0).fill()
            }

            var cursorX: CGFloat = 20.5

            if densityMode == .full {
                let recent = Array(sparklineSamples.suffix(12))
                let maxSpeed = max(recent.map { max($0.downloadBps, $0.uploadBps) }.max() ?? 1.0, 64 * 1024.0)
                let barCount = 12
                let slotW: CGFloat = 1.75
                let baseY: CGFloat = 3.0
                let maxH: CGFloat = 16.0

                for idx in 0..<barCount {
                    let x = cursorX + CGFloat(idx) * (slotW + 0.42)
                    let sampleIndex = recent.count - barCount + idx
                    if sampleIndex >= 0 && sampleIndex < recent.count {
                        let s = recent[sampleIndex]
                        let downRatio = CGFloat(min(1.0, pow(s.downloadBps / maxSpeed, 0.55)))
                        let upRatio = CGFloat(min(1.0, pow(s.uploadBps / maxSpeed, 0.55)))
                        let downH = max(1.6, downRatio * maxH)
                        let upH = max(0.0, upRatio * (maxH * 0.65))

                        activeBlue.withAlphaComponent(0.92).setFill()
                        NSBezierPath(roundedRect: NSRect(x: x, y: baseY, width: slotW, height: downH), xRadius: 0.8, yRadius: 0.8).fill()

                        if upH > 1.2 {
                            NSColor.systemIndigo.withAlphaComponent(0.95).setFill()
                            NSBezierPath(roundedRect: NSRect(x: x, y: baseY, width: slotW, height: min(downH, upH)), xRadius: 0.8, yRadius: 0.8).fill()
                        }
                    } else {
                        inactiveBarColor.setFill()
                        NSBezierPath(roundedRect: NSRect(x: x, y: baseY, width: slotW, height: 1.6), xRadius: 0.8, yRadius: 0.8).fill()
                    }
                }
                cursorX += 26.8
            }

            let upStr = "↑" + ByteFormatter.speedString(uploadBps, compact: true)
            let downStr = "↓" + ByteFormatter.speedString(downloadBps, compact: true)

            (upStr as NSString).draw(at: NSPoint(x: cursorX, y: 11.0), withAttributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 8.6, weight: .semibold),
                .foregroundColor: secondaryColor
            ])
            (downStr as NSString).draw(at: NSPoint(x: cursorX, y: 1.2), withAttributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 8.8, weight: .bold),
                .foregroundColor: primaryColor
            ])
            return true
        }
        image.isTemplate = false
        return image
    }
}
