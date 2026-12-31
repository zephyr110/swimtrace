#!/usr/bin/env swift
// 生成 1024x1024 App 图标：黑底 + 健身三环配色的弧 + 中央游泳图标
// 用法：swift Scripts/make_icon.swift <输出路径.png>

import AppKit

let outputPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "SwimTrace/Assets.xcassets/AppIcon.appiconset/AppIcon.png"

let size = 1024
guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: size,
    pixelsHigh: size,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fatalError("无法创建位图")
}

NSGraphicsContext.saveGraphicsState()
guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { fatalError("无法创建上下文") }
NSGraphicsContext.current = ctx
let cg = ctx.cgContext
let s = CGFloat(size)

// 黑色底
cg.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
cg.fill(CGRect(x: 0, y: 0, width: s, height: s))

func arc(radius: CGFloat, width: CGFloat, startDeg: CGFloat, endDeg: CGFloat, color: CGColor) {
    // CG 坐标 y 向上，角度 0 在右侧；从 start 顺时针画到 end（用负角方向）
    let center = CGPoint(x: s / 2, y: s / 2)
    cg.saveGState()
    cg.setStrokeColor(color)
    cg.setLineWidth(width)
    cg.setLineCap(.round)
    cg.addArc(
        center: center,
        radius: radius,
        startAngle: startDeg * .pi / 180,
        endAngle: endDeg * .pi / 180,
        clockwise: true
    )
    cg.strokePath()
    cg.restoreGState()
}

let cyan = CGColor(red: 0.118, green: 0.918, blue: 0.937, alpha: 1)
let pink = CGColor(red: 0.980, green: 0.067, blue: 0.310, alpha: 1)
let green = CGColor(red: 0.573, green: 0.910, blue: 0.165, alpha: 1)

// 外圈粉、内圈绿（对齐健身三环语言）
arc(radius: 344, width: 92, startDeg: 30, endDeg: -230, color: pink)
arc(radius: 212, width: 92, startDeg: 30, endDeg: -190, color: green)

// 中央游泳图标（SF Symbol，青色）
if let symbol = NSImage(systemSymbolName: "figure.pool.swim", accessibilityDescription: nil) {
    let config = NSImage.SymbolConfiguration(pointSize: 300, weight: .bold)
        .applying(NSImage.SymbolConfiguration(paletteColors: [NSColor(cgColor: cyan) ?? .cyan]))
    if let configured = symbol.withSymbolConfiguration(config) {
        let symbolSize = configured.size
        let maxSide: CGFloat = 320
        let scale = min(maxSide / symbolSize.width, maxSide / symbolSize.height)
        let drawSize = NSSize(width: symbolSize.width * scale, height: symbolSize.height * scale)
        let rect = NSRect(
            x: (s - drawSize.width) / 2,
            y: (s - drawSize.height) / 2,
            width: drawSize.width,
            height: drawSize.height
        )
        configured.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
    }
}

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else {
    fatalError("无法编码 PNG")
}
let url = URL(fileURLWithPath: outputPath)
try png.write(to: url)
print("已生成图标：\(url.path)")
