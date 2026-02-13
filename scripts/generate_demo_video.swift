#!/usr/bin/env swift

import AppKit
import AVFoundation
import CoreGraphics
import CoreVideo
import Foundation

struct DemoPalette {
    static let backgroundA = NSColor(calibratedRed: 0.03, green: 0.10, blue: 0.18, alpha: 1.0)
    static let backgroundB = NSColor(calibratedRed: 0.11, green: 0.26, blue: 0.41, alpha: 1.0)
    static let backgroundC = NSColor(calibratedRed: 0.14, green: 0.43, blue: 0.49, alpha: 1.0)

    static let panel = NSColor(calibratedWhite: 1.0, alpha: 0.08)
    static let panelBorder = NSColor(calibratedWhite: 1.0, alpha: 0.26)

    static let menuBackground = NSColor(calibratedRed: 0.07, green: 0.11, blue: 0.16, alpha: 0.97)
    static let menuRow = NSColor(calibratedWhite: 1.0, alpha: 0.06)
    static let menuHighlight = NSColor(calibratedRed: 0.16, green: 0.64, blue: 0.62, alpha: 0.40)

    static let success = NSColor(calibratedRed: 0.21, green: 0.76, blue: 0.67, alpha: 1.0)
    static let warning = NSColor(calibratedRed: 0.97, green: 0.70, blue: 0.25, alpha: 1.0)

    static let textPrimary = NSColor(calibratedWhite: 0.98, alpha: 1.0)
    static let textMuted = NSColor(calibratedWhite: 0.86, alpha: 1.0)
    static let textSubtle = NSColor(calibratedWhite: 0.74, alpha: 1.0)
}

enum DemoMode {
    case extended
    case internalOnly
}

enum MenuSelection {
    case none
    case internalOnly
    case restoreExtended
    case autoRestore
}

let width = 1280
let height = 720
let fps = 24
let durationSeconds: Double = 17.0
let frameCount = Int(durationSeconds * Double(fps))

let defaultOutput = "assets/demo/navbar-demo.mp4"
let outputPath = CommandLine.arguments.dropFirst().first ?? defaultOutput
let outputURL = URL(fileURLWithPath: outputPath)

try FileManager.default.createDirectory(
    at: outputURL.deletingLastPathComponent(),
    withIntermediateDirectories: true
)
if FileManager.default.fileExists(atPath: outputURL.path) {
    try FileManager.default.removeItem(at: outputURL)
}

let writer = try AVAssetWriter(url: outputURL, fileType: .mp4)
let inputSettings: [String: Any] = [
    AVVideoCodecKey: AVVideoCodecType.h264,
    AVVideoWidthKey: width,
    AVVideoHeightKey: height,
    AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: 2_800_000,
        AVVideoMaxKeyFrameIntervalKey: fps,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
    ],
]

let writerInput = AVAssetWriterInput(mediaType: .video, outputSettings: inputSettings)
writerInput.expectsMediaDataInRealTime = false

let sourceAttributes: [String: Any] = [
    kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
    kCVPixelBufferWidthKey as String: width,
    kCVPixelBufferHeightKey as String: height,
    kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
    kCVPixelBufferCGImageCompatibilityKey as String: true,
]

let adaptor = AVAssetWriterInputPixelBufferAdaptor(
    assetWriterInput: writerInput,
    sourcePixelBufferAttributes: sourceAttributes
)

guard writer.canAdd(writerInput) else {
    fatalError("Unable to add writer input")
}
writer.add(writerInput)

writer.startWriting()
writer.startSession(atSourceTime: .zero)

guard let pool = adaptor.pixelBufferPool else {
    fatalError("Pixel buffer pool unavailable")
}

for frameIndex in 0 ..< frameCount {
    autoreleasepool {
        while !writerInput.isReadyForMoreMediaData {
            usleep(2_000)
        }

        var maybePixelBuffer: CVPixelBuffer?
        let createStatus = CVPixelBufferPoolCreatePixelBuffer(nil, pool, &maybePixelBuffer)
        guard createStatus == kCVReturnSuccess, let pixelBuffer = maybePixelBuffer else {
            fatalError("Failed to create pixel buffer")
        }

        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, []) }

        guard let baseAddress = CVPixelBufferGetBaseAddress(pixelBuffer) else {
            fatalError("Missing base address")
        }

        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

        guard let cg = CGContext(
            data: baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            fatalError("Unable to create CGContext")
        }

        let t = Double(frameIndex) / Double(fps)
        drawFrame(cg, time: t)

        let presentationTime = CMTime(value: CMTimeValue(frameIndex), timescale: CMTimeScale(fps))
        let appended = adaptor.append(pixelBuffer, withPresentationTime: presentationTime)
        if !appended {
            fatalError("Failed to append frame \(frameIndex)")
        }
    }
}

writerInput.markAsFinished()
let semaphore = DispatchSemaphore(value: 0)
writer.finishWriting {
    semaphore.signal()
}
semaphore.wait()

if writer.status != .completed {
    let message = writer.error?.localizedDescription ?? "unknown writer error"
    fatalError("Video generation failed: \(message)")
}

print("Generated demo video at: \(outputURL.path)")

func drawFrame(_ cg: CGContext, time t: Double) {
    let canvasHeight = CGFloat(height)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: false)
    defer { NSGraphicsContext.restoreGraphicsState() }

    func topRect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: x, y: canvasHeight - y - h, width: w, height: h)
    }

    func drawRounded(_ rect: CGRect, radius: CGFloat, fill: NSColor, stroke: NSColor? = nil, lineWidth: CGFloat = 1.0) {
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

    func drawText(
        _ text: String,
        x: CGFloat,
        y: CGFloat,
        size: CGFloat,
        weight: NSFont.Weight = .regular,
        color: NSColor = DemoPalette.textPrimary,
        width: CGFloat = 1000,
        height: CGFloat = 200,
        alignment: NSTextAlignment = .left
    ) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byWordWrapping

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color,
            .paragraphStyle: paragraph,
        ]

        let rect = topRect(x, y, width, height)
        (text as NSString).draw(in: rect, withAttributes: attrs)
    }

    func activeMode(at time: Double) -> DemoMode {
        if time < 6.7 { return .extended }
        if time < 11.4 { return .internalOnly }
        return .extended
    }

    func menuSelection(at time: Double) -> MenuSelection {
        if (time >= 3.0 && time < 6.2) { return .internalOnly }
        if (time >= 9.2 && time < 11.2) { return .restoreExtended }
        if (time >= 13.5 && time < 15.6) { return .autoRestore }
        return .none
    }

    func caption(at time: Double) -> String {
        if time < 3.0 {
            return "External monitor power drops while the dongle is still attached."
        }
        if time < 6.7 {
            return "Menu bar action: Switch to Internal Only."
        }
        if time < 9.2 {
            return "Mac workspace recovers to the built-in display immediately."
        }
        if time < 11.4 {
            return "When power returns, choose Restore Extended from the same menu."
        }
        if time < 13.5 {
            return "Extended layout is restored and usable again."
        }
        return "Optional: enable auto-restore so reconnect events recover automatically."
    }

    func statusPillTitle(mode: DemoMode) -> String {
        mode == .extended ? "Extended" : "Internal Only"
    }

    func menuOpen(at time: Double) -> Bool {
        (time >= 3.0 && time < 6.2) || (time >= 9.2 && time < 11.2) || (time >= 13.5 && time < 15.6)
    }

    let mode = activeMode(at: t)
    let selection = menuSelection(at: t)

    let gradient = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(),
        colors: [
            DemoPalette.backgroundA.cgColor,
            DemoPalette.backgroundB.cgColor,
            DemoPalette.backgroundC.cgColor,
        ] as CFArray,
        locations: [0, 0.55, 1]
    )!
    cg.drawLinearGradient(
        gradient,
        start: CGPoint(x: 0, y: CGFloat(height)),
        end: CGPoint(x: CGFloat(width), y: 0),
        options: []
    )

    drawRounded(topRect(0, 0, CGFloat(width), 42), radius: 0, fill: NSColor(calibratedWhite: 0.04, alpha: 0.92))
    drawText("DockSentry", x: 20, y: 9, size: 16, weight: .semibold, color: DemoPalette.textPrimary, width: 180, height: 24)

    let statusColor = (mode == .extended) ? DemoPalette.success : DemoPalette.warning
    drawRounded(topRect(1040, 6, 220, 30), radius: 15, fill: NSColor(calibratedWhite: 1.0, alpha: 0.10), stroke: NSColor(calibratedWhite: 1.0, alpha: 0.28))
    drawRounded(topRect(1050, 15, 10, 10), radius: 5, fill: statusColor)
    drawText(statusPillTitle(mode: mode), x: 1068, y: 11, size: 14, weight: .medium, color: DemoPalette.textPrimary, width: 170, height: 20)

    drawRounded(topRect(80, 78, 1120, 520), radius: 26, fill: DemoPalette.panel, stroke: DemoPalette.panelBorder)

    drawText("DockSentry", x: 120, y: 132, size: 58, weight: .bold, color: DemoPalette.textPrimary, width: 600, height: 80)
    drawText("One-click recovery for unreliable external monitor power.", x: 120, y: 194, size: 26, weight: .medium, color: DemoPalette.textMuted, width: 760, height: 44)

    drawRounded(topRect(120, 252, 228, 44), radius: 12, fill: NSColor(calibratedRed: 0.97, green: 0.70, blue: 0.25, alpha: 0.22), stroke: NSColor(calibratedRed: 0.97, green: 0.70, blue: 0.25, alpha: 0.76))
    drawText("Menu Bar Utility", x: 145, y: 263, size: 18, weight: .semibold, color: NSColor(calibratedRed: 1.0, green: 0.91, blue: 0.74, alpha: 1.0), width: 190, height: 24)

    let laptopFrame = topRect(120, 322, 380, 216)
    drawRounded(laptopFrame, radius: 20, fill: NSColor(calibratedRed: 0.08, green: 0.14, blue: 0.24, alpha: 1.0), stroke: NSColor(calibratedWhite: 1.0, alpha: 0.28))
    drawRounded(topRect(152, 356, 316, 142), radius: 12, fill: NSColor(calibratedRed: 0.12, green: 0.25, blue: 0.42, alpha: 1.0))
    drawRounded(topRect(224, 510, 172, 10), radius: 5, fill: NSColor(calibratedWhite: 0.80, alpha: 0.45))
    drawText("MacBook Display", x: 220, y: 533, size: 18, weight: .medium, color: DemoPalette.textMuted, width: 180, height: 24)

    let externalActive = (mode == .extended)
    let externalFill = externalActive
        ? NSColor(calibratedRed: 0.10, green: 0.31, blue: 0.52, alpha: 1.0)
        : NSColor(calibratedRed: 0.19, green: 0.20, blue: 0.22, alpha: 1.0)
    let externalStroke = externalActive
        ? NSColor(calibratedRed: 0.31, green: 0.85, blue: 0.81, alpha: 0.70)
        : NSColor(calibratedWhite: 1.0, alpha: 0.20)

    let externalFrame = topRect(560, 300, 560, 248)
    drawRounded(externalFrame, radius: 24, fill: NSColor(calibratedRed: 0.07, green: 0.12, blue: 0.19, alpha: 1.0), stroke: externalStroke)
    drawRounded(topRect(600, 340, 480, 166), radius: 14, fill: externalFill)
    drawRounded(topRect(800, 522, 80, 10), radius: 5, fill: NSColor(calibratedWhite: 0.85, alpha: externalActive ? 0.7 : 0.28))

    let extStatusTitle = externalActive ? "External Connected" : "External Not Rendering"
    let extStatusColor = externalActive ? DemoPalette.success : DemoPalette.warning
    drawRounded(topRect(636, 350, 220, 34), radius: 17, fill: NSColor(calibratedWhite: 0.08, alpha: 0.80), stroke: NSColor(calibratedWhite: 1.0, alpha: 0.22))
    drawRounded(topRect(650, 362, 10, 10), radius: 5, fill: extStatusColor)
    drawText(extStatusTitle, x: 670, y: 357, size: 14, weight: .medium, color: DemoPalette.textPrimary, width: 170, height: 20)

    if menuOpen(at: t) {
        let menuX: CGFloat = 900
        let menuY: CGFloat = 46
        let menuW: CGFloat = 340
        let rowH: CGFloat = 38

        drawRounded(topRect(menuX, menuY, menuW, 308), radius: 14, fill: DemoPalette.menuBackground, stroke: NSColor(calibratedWhite: 1.0, alpha: 0.22))

        let items: [(String, MenuSelection)] = [
            ("Toggle Display Mode", .none),
            ("Switch to Internal Only", .internalOnly),
            ("Restore Extended", .restoreExtended),
            ("Re-detect and rebuild profiles", .none),
            ("Auto-restore when external returns", .autoRestore),
            ("Quit", .none),
        ]

        for (index, item) in items.enumerated() {
            let rowY = menuY + CGFloat(index) * rowH + 10
            drawRounded(topRect(menuX + 10, rowY, menuW - 20, rowH - 4), radius: 9, fill: DemoPalette.menuRow)

            if item.1 == selection {
                drawRounded(topRect(menuX + 10, rowY, menuW - 20, rowH - 4), radius: 9, fill: DemoPalette.menuHighlight)
            }

            drawText(item.0, x: menuX + 24, y: rowY + 8, size: 14, weight: .regular, color: DemoPalette.textPrimary, width: menuW - 40, height: 18)

            if item.1 == .autoRestore {
                let checkboxColor = (t >= 14.0) ? DemoPalette.success : NSColor(calibratedWhite: 1.0, alpha: 0.45)
                drawRounded(topRect(menuX + menuW - 40, rowY + 10, 14, 14), radius: 3, fill: checkboxColor)
            }
        }
    }

    drawRounded(topRect(80, 620, 1120, 56), radius: 14, fill: NSColor(calibratedWhite: 0.02, alpha: 0.40), stroke: NSColor(calibratedWhite: 1.0, alpha: 0.20))
    drawText(caption(at: t), x: 108, y: 638, size: 21, weight: .medium, color: DemoPalette.textPrimary, width: 1060, height: 30)

    drawText("Built from MonitorToggleApp core engine", x: 1060, y: 684, size: 12, weight: .medium, color: DemoPalette.textSubtle, width: 220, height: 18, alignment: .right)
}
