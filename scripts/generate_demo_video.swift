#!/usr/bin/env swift

import AppKit
import AVFoundation
import CoreGraphics
import CoreVideo
import Foundation

struct Theme {
    static let wallpaperA = NSColor(calibratedRed: 0.11, green: 0.36, blue: 0.78, alpha: 1)
    static let wallpaperB = NSColor(calibratedRed: 0.33, green: 0.42, blue: 0.86, alpha: 1)
    static let wallpaperC = NSColor(calibratedRed: 0.72, green: 0.29, blue: 0.56, alpha: 1)

    static let menuBar = NSColor(calibratedWhite: 1.0, alpha: 0.22)

    static let cardFill = NSColor(calibratedWhite: 1.0, alpha: 0.12)
    static let cardStroke = NSColor(calibratedWhite: 1.0, alpha: 0.32)

    static let deviceShell = NSColor(calibratedWhite: 0.07, alpha: 0.95)
    static let deviceInner = NSColor(calibratedWhite: 0.14, alpha: 1.0)

    static let menuLight = NSColor(calibratedWhite: 0.98, alpha: 0.97)
    static let menuBorder = NSColor(calibratedWhite: 0.80, alpha: 0.9)
    static let menuText = NSColor(calibratedWhite: 0.12, alpha: 1)
    static let menuMuted = NSColor(calibratedWhite: 0.34, alpha: 1)
    static let menuSelected = NSColor(calibratedRed: 0.30, green: 0.55, blue: 0.98, alpha: 0.28)

    static let textPrimary = NSColor(calibratedWhite: 0.98, alpha: 1)
    static let textMuted = NSColor(calibratedWhite: 0.90, alpha: 1)

    static let ok = NSColor(calibratedRed: 0.26, green: 0.88, blue: 0.62, alpha: 1)
    static let mirror = NSColor(calibratedRed: 1.00, green: 0.82, blue: 0.43, alpha: 1)
}

enum Mode {
    case extended
    case mirror
}

enum MenuSelection {
    case none
    case switchToMirror
    case restoreExtended
    case autoRestore
}

struct MenuState {
    let visible: Bool
    let progress: CGFloat
    let selection: MenuSelection
    let autoRestoreOn: Bool
}

let width = 1440
let height = 900
let fps = 30
let durationSeconds: Double = 15.0
let frameCount = Int(durationSeconds * Double(fps))

let defaultOutput = "assets/demo/navbar-demo.mp4"
let outputPath = CommandLine.arguments.dropFirst().first ?? defaultOutput
let outputURL = URL(fileURLWithPath: outputPath)

try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
if FileManager.default.fileExists(atPath: outputURL.path) {
    try FileManager.default.removeItem(at: outputURL)
}

let writer = try AVAssetWriter(url: outputURL, fileType: .mp4)
let settings: [String: Any] = [
    AVVideoCodecKey: AVVideoCodecType.h264,
    AVVideoWidthKey: width,
    AVVideoHeightKey: height,
    AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: 4_000_000,
        AVVideoMaxKeyFrameIntervalKey: fps,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
    ],
]

let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
input.expectsMediaDataInRealTime = false

let attrs: [String: Any] = [
    kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
    kCVPixelBufferWidthKey as String: width,
    kCVPixelBufferHeightKey as String: height,
    kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
    kCVPixelBufferCGImageCompatibilityKey as String: true,
]

let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: attrs)

guard writer.canAdd(input) else {
    fatalError("Unable to add writer input")
}
writer.add(input)
writer.startWriting()
writer.startSession(atSourceTime: .zero)

guard let pool = adaptor.pixelBufferPool else {
    fatalError("Pixel buffer pool unavailable")
}

for frameIndex in 0 ..< frameCount {
    autoreleasepool {
        while !input.isReadyForMoreMediaData {
            usleep(2_000)
        }

        var maybeBuffer: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &maybeBuffer) == kCVReturnSuccess,
              let pixelBuffer = maybeBuffer else {
            fatalError("Failed to create pixel buffer")
        }

        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            fatalError("Pixel buffer base address unavailable")
        }

        guard let cg = CGContext(
            data: baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(pixelBuffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        ) else {
            fatalError("Unable to create CGContext")
        }

        let t = Double(frameIndex) / Double(fps)
        drawFrame(cg, time: t)

        let pts = CMTime(value: CMTimeValue(frameIndex), timescale: CMTimeScale(fps))
        if !adaptor.append(pixelBuffer, withPresentationTime: pts) {
            fatalError("Failed to append frame \(frameIndex)")
        }
    }
}

input.markAsFinished()
let sem = DispatchSemaphore(value: 0)
writer.finishWriting { sem.signal() }
sem.wait()

if writer.status != .completed {
    fatalError(writer.error?.localizedDescription ?? "Unknown writer error")
}

print("Generated demo video at: \(outputURL.path)")

func drawFrame(_ cg: CGContext, time t: Double) {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: false)
    defer { NSGraphicsContext.restoreGraphicsState() }

    let canvasHeight = CGFloat(height)

    func topRect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: x, y: canvasHeight - y - h, width: w, height: h)
    }

    func clamp(_ value: Double, min: Double = 0, max: Double = 1) -> Double {
        Swift.max(min, Swift.min(max, value))
    }

    func easeOut(_ value: Double) -> CGFloat {
        let x = clamp(value)
        return CGFloat(1 - pow(1 - x, 3))
    }

    func drawRounded(_ rect: CGRect, radius: CGFloat, fill: NSColor, stroke: NSColor? = nil, lineWidth: CGFloat = 1) {
        let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        cg.addPath(path)
        cg.setFillColor(fill.cgColor)
        cg.fillPath()
        if let stroke {
            cg.addPath(path)
            cg.setStrokeColor(stroke.cgColor)
            cg.setLineWidth(lineWidth)
            cg.strokePath()
        }
    }

    func drawShadow(for rect: CGRect, blur: CGFloat = 18, alpha: CGFloat = 0.24) {
        let shadowRect = rect.offsetBy(dx: 0, dy: -3)
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -2), blur: blur, color: NSColor(calibratedWhite: 0, alpha: alpha).cgColor)
        cg.setFillColor(NSColor.clear.cgColor)
        cg.fill(shadowRect)
        cg.restoreGState()
    }

    func drawText(
        _ text: String,
        x: CGFloat,
        y: CGFloat,
        size: CGFloat,
        weight: NSFont.Weight = .regular,
        color: NSColor = Theme.textPrimary,
        width: CGFloat = 1000,
        height: CGFloat = 80,
        alignment: NSTextAlignment = .left
    ) {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.lineBreakMode = .byWordWrapping

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color,
            .paragraphStyle: style,
        ]

        let rect = topRect(x, y, width, height)
        (text as NSString).draw(in: rect, withAttributes: attrs)
    }

    func drawWallpaper() {
        let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [Theme.wallpaperA.cgColor, Theme.wallpaperB.cgColor, Theme.wallpaperC.cgColor] as CFArray,
            locations: [0.0, 0.54, 1.0]
        )!
        cg.drawLinearGradient(
            gradient,
            start: CGPoint(x: 120, y: canvasHeight),
            end: CGPoint(x: CGFloat(width), y: 0),
            options: []
        )

        cg.setFillColor(NSColor(calibratedRed: 0.88, green: 0.95, blue: 1.00, alpha: 0.24).cgColor)
        cg.fillEllipse(in: topRect(930, 35, 620, 340))
        cg.setFillColor(NSColor(calibratedRed: 1.00, green: 0.82, blue: 0.90, alpha: 0.18).cgColor)
        cg.fillEllipse(in: topRect(130, 520, 760, 400))
    }

    func mode(at time: Double) -> Mode {
        if time < 5.2 { return .extended }
        if time < 10.6 { return .mirror }
        return .extended
    }

    func menuState(at time: Double) -> MenuState {
        func openWindow(start: Double, end: Double, selection: MenuSelection, autoRestoreOn: Bool) -> MenuState {
            if time < start || time > end {
                return MenuState(visible: false, progress: 0, selection: .none, autoRestoreOn: autoRestoreOn)
            }
            let enter = easeOut((time - start) / 0.20)
            let exit = easeOut((end - time) / 0.20)
            return MenuState(visible: true, progress: min(enter, exit), selection: selection, autoRestoreOn: autoRestoreOn)
        }

        if time >= 2.0 && time <= 4.8 {
            return openWindow(start: 2.0, end: 4.8, selection: .switchToMirror, autoRestoreOn: false)
        }
        if time >= 7.8 && time <= 10.1 {
            return openWindow(start: 7.8, end: 10.1, selection: .restoreExtended, autoRestoreOn: false)
        }
        if time >= 12.0 && time <= 14.0 {
            return openWindow(start: 12.0, end: 14.0, selection: .autoRestore, autoRestoreOn: true)
        }
        return MenuState(visible: false, progress: 0, selection: .none, autoRestoreOn: time >= 14.0)
    }

    func caption(at time: Double) -> String {
        if time < 2.0 { return "Extended workspace is active." }
        if time < 5.2 { return "Menu bar -> Switch to Internal Only (Mirror)." }
        if time < 7.8 { return "Mirror mode keeps both displays in sync." }
        if time < 10.6 { return "Restore Extended when you want dual-screen layout again." }
        if time < 12.0 { return "Extended workspace restored." }
        return "Optional: enable auto-restore for reconnect events." }

    func drawAppWindow(in rect: CGRect, title: String, accent: NSColor, detailVariant: Int) {
        drawRounded(rect, radius: 10, fill: NSColor(calibratedWhite: 0.96, alpha: 0.98), stroke: NSColor(calibratedWhite: 0.80, alpha: 1))

        let titleBar = CGRect(x: rect.minX, y: rect.maxY - 26, width: rect.width, height: 26)
        drawRounded(titleBar, radius: 9, fill: NSColor(calibratedWhite: 0.93, alpha: 1))

        let dotY = titleBar.midY - 3
        drawRounded(CGRect(x: rect.minX + 10, y: dotY, width: 6, height: 6), radius: 3, fill: NSColor(calibratedRed: 0.99, green: 0.42, blue: 0.37, alpha: 1))
        drawRounded(CGRect(x: rect.minX + 20, y: dotY, width: 6, height: 6), radius: 3, fill: NSColor(calibratedRed: 1.00, green: 0.74, blue: 0.30, alpha: 1))
        drawRounded(CGRect(x: rect.minX + 30, y: dotY, width: 6, height: 6), radius: 3, fill: NSColor(calibratedRed: 0.30, green: 0.82, blue: 0.44, alpha: 1))

        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10, weight: .medium),
            .foregroundColor: NSColor(calibratedWhite: 0.26, alpha: 1),
        ]
        (title as NSString).draw(
            in: CGRect(x: rect.minX + 50, y: rect.maxY - 20, width: rect.width - 60, height: 14),
            withAttributes: titleAttrs
        )

        let sidebar = CGRect(x: rect.minX + 8, y: rect.minY + 8, width: rect.width * 0.22, height: rect.height - 44)
        drawRounded(sidebar, radius: 6, fill: NSColor(calibratedWhite: 0.90, alpha: 1))

        for index in 0 ..< 5 {
            let y = sidebar.maxY - CGFloat(18 + (index * 14))
            drawRounded(CGRect(x: sidebar.minX + 8, y: y, width: sidebar.width - 16, height: 7), radius: 3.5, fill: NSColor(calibratedWhite: 0.80 - (CGFloat(index) * 0.03), alpha: 1))
        }

        let contentLeft = sidebar.maxX + 10
        let contentWidth = rect.maxX - contentLeft - 10

        drawRounded(CGRect(x: contentLeft, y: rect.maxY - 56, width: contentWidth * 0.42, height: 10), radius: 5, fill: accent)

        for row in 0 ..< 7 {
            let y = rect.maxY - CGFloat(76 + (row * 16))
            let lineWidth = contentWidth * (row % 3 == 0 ? 0.92 : (row % 3 == 1 ? 0.76 : 0.63))
            drawRounded(CGRect(x: contentLeft, y: y, width: lineWidth, height: 7), radius: 3.5, fill: NSColor(calibratedWhite: 0.74 - (CGFloat(detailVariant) * 0.03), alpha: 1))
        }
    }

    let currentMode = mode(at: t)
    let currentMenu = menuState(at: t)

    drawWallpaper()

    // Top menu bar
    drawRounded(topRect(0, 0, CGFloat(width), 40), radius: 0, fill: Theme.menuBar)
    drawText("Monitor Toggle App", x: 18, y: 10, size: 14, weight: .medium, color: Theme.textPrimary, width: 230, height: 18)

    let statusColor = currentMode == .extended ? Theme.ok : Theme.mirror
    let statusText = currentMode == .extended ? "Extended" : "Mirror"
    drawRounded(topRect(1182, 7, 110, 26), radius: 13, fill: NSColor(calibratedWhite: 1, alpha: 0.22), stroke: NSColor(calibratedWhite: 1, alpha: 0.35))
    drawRounded(topRect(1192, 16, 8, 8), radius: 4, fill: statusColor)
    drawText(statusText, x: 1207, y: 12, size: 13, weight: .medium, color: Theme.textPrimary, width: 72, height: 16)

    let appIconRect = topRect(1310, 7, 26, 26)
    drawRounded(appIconRect, radius: 6, fill: NSColor(calibratedWhite: 1, alpha: 0.24), stroke: NSColor(calibratedWhite: 1, alpha: 0.36))
    drawRounded(topRect(1316, 13, 14, 10), radius: 2, fill: NSColor(calibratedWhite: 1, alpha: 0.85))

    // Main glass panel
    let panelRect = topRect(110, 90, 1220, 720)
    drawRounded(panelRect, radius: 24, fill: Theme.cardFill, stroke: Theme.cardStroke)

    drawText("Toggle display modes from the menu bar", x: 170, y: 150, size: 42, weight: .semibold, color: Theme.textPrimary, width: 760, height: 52)
    drawText("Extended and Mirror workflows, with quick restore when needed.", x: 170, y: 204, size: 24, weight: .regular, color: Theme.textMuted, width: 780, height: 30)

    // Device area
    let laptopFrame = topRect(180, 310, 420, 260)
    drawShadow(for: laptopFrame)
    drawRounded(laptopFrame, radius: 16, fill: Theme.deviceShell, stroke: NSColor(calibratedWhite: 1, alpha: 0.20))
    let laptopScreen = CGRect(x: laptopFrame.minX + 18, y: laptopFrame.minY + 20, width: laptopFrame.width - 36, height: laptopFrame.height - 42)
    drawRounded(laptopScreen, radius: 10, fill: Theme.deviceInner)

    let externalFrame = topRect(650, 210, 620, 360)
    drawShadow(for: externalFrame)
    drawRounded(externalFrame, radius: 18, fill: Theme.deviceShell, stroke: NSColor(calibratedWhite: 1, alpha: 0.22))
    let externalScreen = CGRect(x: externalFrame.minX + 22, y: externalFrame.minY + 24, width: externalFrame.width - 44, height: externalFrame.height - 56)
    drawRounded(externalScreen, radius: 11, fill: Theme.deviceInner)

    // External stand
    drawRounded(topRect(905, 580, 110, 10), radius: 5, fill: NSColor(calibratedWhite: 0.78, alpha: 0.7))
    drawRounded(topRect(946, 552, 28, 28), radius: 8, fill: NSColor(calibratedWhite: 0.62, alpha: 0.52))

    // Workspace content
    let internalWindow = CGRect(x: laptopScreen.minX + 16, y: laptopScreen.minY + 18, width: laptopScreen.width - 32, height: laptopScreen.height - 36)
    drawAppWindow(in: internalWindow, title: "Notes", accent: NSColor(calibratedRed: 0.30, green: 0.53, blue: 0.95, alpha: 1), detailVariant: 0)

    let externalWindow = CGRect(x: externalScreen.minX + 20, y: externalScreen.minY + 20, width: externalScreen.width - 40, height: externalScreen.height - 40)
    if currentMode == .extended {
        drawAppWindow(in: externalWindow, title: "Project Board", accent: NSColor(calibratedRed: 0.31, green: 0.74, blue: 0.56, alpha: 1), detailVariant: 1)
    } else {
        drawAppWindow(in: externalWindow, title: "Notes (Mirrored)", accent: NSColor(calibratedRed: 0.30, green: 0.53, blue: 0.95, alpha: 1), detailVariant: 0)
    }

    // Mode indicator
    drawRounded(topRect(180, 588, 246, 38), radius: 11, fill: NSColor(calibratedWhite: 1, alpha: 0.16), stroke: NSColor(calibratedWhite: 1, alpha: 0.30))
    drawText("Mode: \(currentMode == .extended ? "Extended" : "Mirror")", x: 195, y: 612, size: 18, weight: .medium, color: currentMode == .extended ? Theme.ok : Theme.mirror, width: 220, height: 24)

    drawText("MacBook", x: 298, y: 590, size: 14, weight: .medium, color: Theme.textMuted, width: 120, height: 18, alignment: .center)
    drawText("External", x: 936, y: 590, size: 14, weight: .medium, color: Theme.textMuted, width: 120, height: 18, alignment: .center)

    if currentMode == .extended {
        cg.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: 0.52).cgColor)
        cg.setLineWidth(2)
        cg.move(to: CGPoint(x: 604, y: canvasHeight - 438))
        cg.addLine(to: CGPoint(x: 646, y: canvasHeight - 420))
        cg.strokePath()
    } else {
        drawRounded(topRect(603, 422, 40, 30), radius: 6, fill: NSColor(calibratedWhite: 1, alpha: 0.16), stroke: NSColor(calibratedWhite: 1, alpha: 0.34))
        drawRounded(topRect(611, 430, 24, 14), radius: 3, fill: NSColor(calibratedWhite: 1, alpha: 0.58))
    }

    // Menu dropdown (high visibility)
    if currentMenu.visible {
        let alpha = currentMenu.progress
        let scale = 0.97 + (0.03 * alpha)

        let menuWidth: CGFloat = 388
        let menuHeight: CGFloat = 292
        let anchorX: CGFloat = 1036
        let anchorY: CGFloat = 44

        let w = menuWidth * scale
        let h = menuHeight * scale
        let x = anchorX + (menuWidth - w)
        let y = anchorY + 2

        let menuRect = topRect(x, y, w, h)
        drawShadow(for: menuRect, blur: 24, alpha: 0.30)
        drawRounded(menuRect, radius: 14, fill: Theme.menuLight.withAlphaComponent(alpha), stroke: Theme.menuBorder.withAlphaComponent(alpha), lineWidth: 1)

        let items: [(String, MenuSelection)] = [
            ("Toggle Display Mode", .none),
            ("Switch to Internal Only", .switchToMirror),
            ("Restore Extended", .restoreExtended),
            ("Re-detect and rebuild profiles", .none),
            ("Auto-restore when external returns", .autoRestore),
            ("Quit", .none),
        ]

        let rowH: CGFloat = 42
        let inset: CGFloat = 12

        for (index, item) in items.enumerated() {
            let rowY = y + inset + CGFloat(index) * rowH
            let rowRect = topRect(x + 10, rowY, w - 20, rowH - 5)

            drawRounded(rowRect, radius: 9, fill: NSColor(calibratedWhite: 0.93, alpha: 0.72 * alpha))
            if item.1 == currentMenu.selection {
                drawRounded(rowRect, radius: 9, fill: Theme.menuSelected.withAlphaComponent(alpha), stroke: NSColor(calibratedRed: 0.30, green: 0.55, blue: 0.98, alpha: 0.45 * alpha))
            }

            drawText(
                item.0,
                x: x + 24,
                y: rowY + 10,
                size: 15,
                weight: item.1 == currentMenu.selection ? .semibold : .regular,
                color: Theme.menuText.withAlphaComponent(alpha),
                width: w - 68,
                height: 20
            )

            if item.1 == .autoRestore {
                let boxColor = currentMenu.autoRestoreOn
                    ? NSColor(calibratedRed: 0.22, green: 0.73, blue: 0.44, alpha: alpha)
                    : Theme.menuMuted.withAlphaComponent(0.35 * alpha)
                drawRounded(topRect(x + w - 34, rowY + 12, 14, 14), radius: 3, fill: boxColor)
            }
        }
    }

    // Bottom caption
    drawRounded(topRect(288, 835, 864, 44), radius: 12, fill: NSColor(calibratedWhite: 0.06, alpha: 0.40), stroke: NSColor(calibratedWhite: 1, alpha: 0.22))
    drawText(caption(at: t), x: 312, y: 863, size: 19, weight: .medium, color: Theme.textPrimary, width: 816, height: 24, alignment: .center)
}
