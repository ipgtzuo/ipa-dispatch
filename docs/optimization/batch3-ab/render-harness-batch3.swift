import SwiftUI
import AppKit

@MainActor @main
struct HostRender {
    nonisolated(unsafe) static var exitCode: Int32 = 0
    static func main() {
        defer { exit(exitCode) }
        _ = NSApplication.shared
        let a = CommandLine.arguments
        let outDir = a.count > 1 ? a[1] : "/tmp/ab/out"
        try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
        let model = AppModel()

        func snap<V: View>(_ v: V, _ name: String, _ w: CGFloat, _ h: CGFloat) {
            let host = NSHostingView(rootView: AnyView(v.environmentObject(model).environment(\.colorScheme, .dark)))
            host.frame = NSRect(x: 0, y: 0, width: w, height: h)
            let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: w, height: h),
                               styleMask: [.borderless], backing: .buffered, defer: false)
            win.contentView = host
            host.layoutSubtreeIfNeeded()
            win.displayIfNeeded()
            guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
                print("FAIL rep \(name)"); exitCode = 1; return
            }
            rep.size = NSSize(width: w, height: h)
            rep.pixelsWide = Int(w * 2); rep.pixelsHigh = Int(h * 2)
            host.cacheDisplay(in: host.bounds, to: rep)
            guard let png = rep.representation(using: .png, properties: [:]) else {
                print("FAIL png \(name)"); exitCode = 1; return
            }
            do { try png.write(to: URL(fileURLWithPath: "\(outDir)/\(name).png")) } catch {
                print("FAIL write \(name): \(error)"); exitCode = 1; return
            }
            print("wrote \(outDir)/\(name).png \(rep.pixelsWide)x\(rep.pixelsHigh)")
        }

        snap(ContentView(), "01-content", 1180, 760)
        snap(CertificateManagerSheet(), "02-cert-manager", 660, 580)
        snap(ImportCertificateSheet(), "import-sheet", 520, 420)
        snap(AppTile(initial: "P", index: 1), "03-apptile", 120, 72)
        snap(StatusStamp(status: .done), "04-stamp", 110, 44)
        snap(ErrorBanner(text: "签名失败：描述文件不匹配所选设备"), "05-error", 420, 96)
    }
}
