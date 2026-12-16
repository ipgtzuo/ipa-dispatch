import SwiftUI
import AppKit

@MainActor @main
struct RenderHarness2 {
    nonisolated(unsafe) static var exitCode: Int32 = 0
    static func main() {
        defer { exit(exitCode) }
        _ = NSApplication.shared
        let a = CommandLine.arguments
        let outDir = a.count > 1 ? a[1] : "/tmp/rnd-out"
        try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
        let model = AppModel()
        func render<V: View>(_ v: V, _ name: String, _ w: CGFloat, _ h: CGFloat) {
            let view = v.environmentObject(model).environment(\.colorScheme, .dark).frame(width: w, height: h)
            let r = ImageRenderer(content: view); r.scale = 2
            guard let ns = r.nsImage, let tiff = ns.tiffRepresentation,
                  let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:]) else {
                print("FAIL \(name)"); return
            }
            let p = "\(outDir)/\(name).png"
            do { try png.write(to: URL(fileURLWithPath: p)) }
            catch { print("FAIL write \(name): \(error)"); exitCode = 1; return }
            print("wrote \(p) \(Int(ns.size.width * 2))x\(Int(ns.size.height * 2)) px")
        }
        render(ContentView(), "01-content", 1180, 760)
        render(CertificateManagerSheet(), "02-cert-manager", 660, 580)
        render(ImportCertificateSheet(), "import-sheet", 520, 420)
    }
}
