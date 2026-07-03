#!/usr/bin/env swift

import CoreGraphics
import Foundation
import ImageIO

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1])
let size = 1024
let rect = CGRect(x: 0, y: 0, width: size, height: size)

let colorSpace = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!

let colors = [
    CGColor(red: 0.15, green: 0.35, blue: 0.75, alpha: 1.0),
    CGColor(red: 0.25, green: 0.55, blue: 0.85, alpha: 1.0)
] as CFArray
let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: size, y: size), options: [])

let clipPath = CGPath(roundedRect: rect, cornerWidth: 200, cornerHeight: 200, transform: nil)
ctx.addPath(clipPath)
ctx.clip()

ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.25))
ctx.setLineWidth(36)
ctx.setLineCap(.round)
ctx.addArc(center: CGPoint(x: 512, y: 380), radius: 200, startAngle: .pi * 0.75, endAngle: .pi * 2.25, clockwise: false)
ctx.strokePath()

ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.9))
ctx.addArc(center: CGPoint(x: 512, y: 380), radius: 200, startAngle: .pi * 0.75, endAngle: .pi * 1.65, clockwise: false)
ctx.strokePath()

ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
ctx.fillEllipse(in: CGRect(x: 460, y: 300, width: 104, height: 104))

let barWidth: CGFloat = 60
let barSpacing: CGFloat = 30
let barBase: CGFloat = 180
let barHeights: [CGFloat] = [160, 220, 120, 180, 200]
let startX = (CGFloat(size) - (barWidth * 5 + barSpacing * 4)) / 2

for (i, h) in barHeights.enumerated() {
    let alpha: CGFloat = 0.5 + CGFloat(i) * 0.1
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: alpha))
    let barRect = CGRect(x: startX + CGFloat(i) * (barWidth + barSpacing), y: barBase - h, width: barWidth, height: h)
    let barPath = CGPath(roundedRect: barRect, cornerWidth: 8, cornerHeight: 8, transform: nil)
    ctx.addPath(barPath)
    ctx.fillPath()
}

guard let cgImage = ctx.makeImage() else {
    print("Failed to create image")
    exit(1)
}

let outputURL = outputDir.appendingPathComponent("icon_1024.png")
let dest = CGImageDestinationCreateWithURL(outputURL as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, cgImage, nil)
CGImageDestinationFinalize(dest)
print("Generated \(outputURL.path)")
