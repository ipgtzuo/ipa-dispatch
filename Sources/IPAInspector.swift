import Foundation

enum IPAInspector {
    static func inspect(_ url: URL, id: UUID? = nil) async -> IPAItem {
        var item = IPAItem(id: id ?? UUID(), url: url)
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        do {
            let localURL = try await ICloudFile.ensureAvailable(url)
            if let size = (try? localURL.resourceValues(forKeys: [.fileSizeKey]))?.fileSize {
                item.size = Int64(size)
            }
            let listing = try await Shell.capture("/usr/bin/unzip", ["-Z1", localURL.path])
            let lines = listing.split(separator: "\n").map(String.init)
            guard let infoPath = lines.first(where: { line in
                let parts = line.split(separator: "/")
                return parts.count == 3
                    && parts[0] == "Payload"
                    && parts[1].hasSuffix(".app")
                    && parts[2] == "Info.plist"
            }) else {
                item.status = .failed
                item.message = "No Payload/*.app/Info.plist found."
                return item
            }
            let data = try await Shell.captureData("/usr/bin/unzip", ["-p", localURL.path, infoPath])
            guard let plist = try PropertyListSerialization.propertyList(
                from: data,
                options: [],
                format: nil
            ) as? [String: Any] else {
                item.status = .failed
                item.message = "Could not read Info.plist."
                return item
            }

            let display = (plist["CFBundleDisplayName"] as? String)
                ?? (plist["CFBundleName"] as? String)
                ?? url.deletingPathExtension().lastPathComponent
            item.name = display
            item.bundleID = plist["CFBundleIdentifier"] as? String ?? ""
            item.version = plist["CFBundleShortVersionString"] as? String
                ?? plist["CFBundleVersion"] as? String
                ?? ""
            if item.bundleID.isEmpty {
                item.status = .failed
                item.message = "Missing CFBundleIdentifier."
            } else {
                item.status = .queued
                let prefix = String(infoPath.dropLast("Info.plist".count))
                let icons = lines.filter { path in
                    let file = path.dropFirst(prefix.count).lowercased()
                    return path.hasPrefix(prefix) && !file.contains("/") && file.hasSuffix(".png")
                        && (file.hasPrefix("appicon") || file.hasPrefix("icon"))
                        && !path.contains(where: { "*?[]".contains($0) })
                }
                if let icon = icons.first(where: { $0.contains("@3x") }) ?? icons.first {
                    item.iconData = readIcon(localURL, entry:icon)
                }
            }
        } catch {
            item.status = .failed
            item.message = error.localizedDescription
        }
        return item
    }

    private static func readIcon(_ file: URL, entry: String) -> Data? {
        let proc = Process()
        let pipe = Pipe()
        proc.executableURL = URL(fileURLWithPath:"/usr/bin/unzip")
        proc.arguments = ["-p",file.path,entry]
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do { try proc.run() } catch { return nil }
        defer { pipe.fileHandleForReading.closeFile(); proc.waitUntilExit() }
        let data = pipe.fileHandleForReading.readData(ofLength: 2_000_001)
        guard data.count <= 2_000_000, data.count > 24,
              data.starts(with:[137,80,78,71,13,10,26,10]),
              data[16...19].reduce(0, { $0 * 256 + Int($1) }) <= 1024,
              data[20...23].reduce(0, { $0 * 256 + Int($1) }) <= 1024 else { return nil }
        return data
    }
}
