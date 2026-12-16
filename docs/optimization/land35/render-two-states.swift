// #35 附带的 headless 对照渲染脚手架（只编 Theme.swift + 本文件，不依赖 App 其它源码）
// 复现：
//   cd ipa-dispatch
//   xcrun swiftc -O -parse-as-library -target arm64-apple-macosx14.0 \
//       Sources/Theme.swift docs/optimization/land35/render-two-states.swift -o /tmp/render-two-states
//   /tmp/render-two-states docs/optimization/land35/render
// 输出：<out>/{light,dark}-<case>.png（200×60pt @2x）+ 每张的像素读数表（stdout）。
// 读法：按钮 34pt 高、居中放在 200×60pt 的 Theme.surface 上；
//   fillTop/fillBottom = 中心列在文字上下方各取一点（避开字形）；
//   label = 按钮区域内离填充色最远的像素（字形内部实色）。

import SwiftUI
import AppKit

enum Kind: String, CaseIterable {
    case primaryEnabled = "primary-enabled"
    case primaryDisabled = "primary-disabled"
    case primaryExplicitOff = "primary-explicit-off"
    case secondaryEnabled = "secondary-enabled"
    case secondaryDisabled = "secondary-disabled"
}

@MainActor
func makeContent(_ kind: Kind) -> some View {
    Group {
        switch kind {
        case .primaryEnabled:
            Button("保存") {}.buttonStyle(PrimaryButtonStyle())
        case .primaryDisabled:
            Button("保存") {}.buttonStyle(PrimaryButtonStyle()).disabled(true)
        case .primaryExplicitOff:
            Button("保存") {}.buttonStyle(PrimaryButtonStyle(enabled: false))
        case .secondaryEnabled:
            Button("取消") {}.buttonStyle(SecondaryButtonStyle())
        case .secondaryDisabled:
            Button("取消") {}.buttonStyle(SecondaryButtonStyle()).disabled(true)
        }
    }
}

@MainActor
func rgb(_ c: NSColor) -> (Int, Int, Int) {
    let s = c.usingColorSpace(.sRGB) ?? c
    return (Int(round(s.redComponent * 255)), Int(round(s.greenComponent * 255)), Int(round(s.blueComponent * 255)))
}

func hex(_ c: (Int, Int, Int)) -> String { String(format: "#%02X%02X%02X", c.0, c.1, c.2) }

func dist(_ a: (Int, Int, Int), _ b: (Int, Int, Int)) -> Int {
    let dr = a.0 - b.0, dg = a.1 - b.1, db = a.2 - b.2
    return dr * dr + dg * dg + db * db
}

@main
struct RenderTwoStates {
    @MainActor static func main() {
        _ = NSApplication.shared
        let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "docs/optimization/land35/render"
        try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
        print("scheme\tcase\tfillTop\tfillBottom\tlabel\tborder(centerRow左侧首个非底色像素)\tpx")
        for (schemeName, scheme) in [("light", ColorScheme.light), ("dark", ColorScheme.dark)] {
            for kind in Kind.allCases {
                let view = makeContent(kind)
                    .frame(width: 200, height: 60)
                    .background(Theme.surface)
                    .environment(\.colorScheme, scheme)
                let r = ImageRenderer(content: view)
                r.scale = 2
                guard let cg = r.cgImage else { print("NO CGImage \(schemeName) \(kind.rawValue)"); continue }
                let rep = NSBitmapImageRep(cgImage: cg)
                if let data = rep.representation(using: .png, properties: [:]) {
                    try? data.write(to: URL(fileURLWithPath: "\(outDir)/\(schemeName)-\(kind.rawValue).png"))
                }
                let w = rep.pixelsWide, h = rep.pixelsHigh
                var rows: [String] = []
                var px: [String] = []
                for _ in 0..<1 { rows.append("\(schemeName)\t\(kind.rawValue)\t\(w)x\(h)") }
                // 像素读数前先把原始行打出来（尺寸）
                print("SIZE\t\(schemeName)\t\(kind.rawValue)\t\(w)x\(h)")
                func color(_ x: Int, _ y: Int) -> (Int, Int, Int) {
                    let c = rep.colorAt(x: min(max(x, 0), w - 1), y: min(max(y, 0), h - 1)) ?? .black
                    return rgb(c)
                }
                let bg = color(2, h / 2)
                // 左侧边界：中心行从 x=0 起第一个与底色明显不同的像素
                var leftEdge = -1
                for x in 0..<w where dist(color(x, h / 2), bg) > 900 { leftEdge = x; break }
                let fillTop = color(w / 2, 34)       // 按钮 34pt 高居中：26..94px；34px 在顶部内侧、文字上方
                let fillBottom = color(w / 2, h - 34) // 对称：底部内侧
                var label = fillTop, best = 0
                if leftEdge >= 0 {
                    for x in stride(from: leftEdge + 6, to: w - 6, by: 1) {
                        for y in stride(from: 38, to: h - 32, by: 1) {
                            let c = color(x, y)
                            let d = dist(c, fillTop) + dist(c, fillBottom)
                            if d > best { best = d; label = c }
                        }
                    }
                }
                let border = leftEdge >= 0 ? hex(color(leftEdge, h / 2)) : "-"
                print("\(schemeName)\t\(kind.rawValue)\t\(hex(fillTop))\t\(hex(fillBottom))\t\(hex(label))\t\(border)\tbg=\(hex(bg)) leftEdge=\(leftEdge)")
                _ = px; _ = rows
            }
        }
    }
}
