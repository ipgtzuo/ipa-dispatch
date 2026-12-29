import Foundation
import SwiftUI

struct InstalledApp: Identifiable, Equatable {
    let bundleID: String
    let name: String
    let version: String
    let bundleVersion: String
    var id: String { bundleID }
}

struct AppUpdateSource: Identifiable, Codable, Equatable {
    enum Kind: String, Codable { case altStore, gitHub }

    var id: UUID = UUID()
    var kind: Kind
    var name: String
    var url: String = ""
    var repo: String = ""
    var bundleID: String = ""
    var appName: String = ""

    var subtitle: String {
        switch kind {
        case .altStore: return url
        case .gitHub: return repo + (bundleID.isEmpty ? "" : " · " + bundleID)
        }
    }
}

struct GitHubRepoHit: Identifiable, Equatable {
    let id: Int
    let fullName: String
    let name: String
    let owner: String
    let description: String?
    let stars: Int
    let htmlURL: String
    let updatedAt: String
}

struct AppUpdate: Identifiable, Equatable {
    let id = UUID()
    let app: InstalledApp
    let latestVersion: String
    let downloadURL: URL?
    let sourceName: String
    let sourceKind: AppUpdateSource.Kind
    let size: Int64?
    let notes: String?

    var versionLine: String { "\(app.version) → \(latestVersion)" }
    var sizeLabel: String? {
        guard let size, size > 0 else { return nil }
        if size >= 1_073_741_824 { return String(format: "%.2f GB", Double(size) / 1_073_741_824) }
        return String(format: "%.0f MB", Double(size) / 1_048_576)
    }
}

@MainActor
final class UpdateCenterModel: ObservableObject {
    /// #34 B1：语言由 AppModel 赋值（AppModel.updates = UpdateCenterModel()，init/setLanguage 两处同步）
    var language: AppLanguage = AppLanguage(rawValue: UserDefaults.standard.string(forKey: "appLanguage") ?? "") ?? .systemDefault
    @Published private(set) var installedApps: [InstalledApp] = []
    @Published private(set) var updates: [AppUpdate] = []
    @Published private(set) var sources: [AppUpdateSource] = []
    @Published private(set) var scanLog: [String] = []
    @Published private(set) var matched = Set<String>()
    @Published private(set) var failedSources = Set<UUID>()
    @Published private(set) var lastScan: Date?
    @Published private(set) var scannedDevice: String?
    @Published var isScanning = false
    @Published var message: String?
    @Published var downloadError: String?
    @Published var downloadingUpdateID: UUID?
    @Published var downloadProgress: Double = 0
    @Published var downloadedBytes: Int64 = 0
    @Published var downloadTotal: Int64 = 0
    @Published var downloadSpeed: Double = 0
    @Published var isBatchUpdating = false
    @Published var batchStatus = ""

    var onDownloaded: ((URL, AppUpdate, Bool) -> Void)?
    var onBatchCompleted: (([URL], Bool) -> Void)?
    private var downloader: URLDownloader?
    private var downloadInstallAfter = false
    private var batchQueue: [AppUpdate] = []
    private var batchURLs: [URL] = []
    private var batchTotal = 0
    private var batchInstallAfter = false
    private var batchCancelled = false

    private static let sourcesURL = AppPaths.support.appendingPathComponent("update-sources.json")
    private static let downloadsURL: URL = {
        let base = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!
        let url = base.appendingPathComponent("IPA Dispatch Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    init() { loadSources() }

    func appendScanLog(_ line: String) {
        scanLog.append(line)
        if scanLog.count > 200 { scanLog.removeFirst(scanLog.count - 200) }
    }

    func clearScanLog() { scanLog.removeAll() }

    func loadSources() {
        guard let data = try? Data(contentsOf: Self.sourcesURL),
              let decoded = try? JSONDecoder().decode([AppUpdateSource].self, from: data) else { return }
        sources = decoded
    }

    func saveSources() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(sources) {
            try? data.write(to: Self.sourcesURL, options: .atomic)
        }
    }

    /// 把系统错误翻译成用户能转述的一句话（原始英文只进日志，见 error.rawSuffix）。
    private func friendlyReason(_ error: Error) -> String {
        if let failure = error as? DeviceReadError {
            switch failure {
            case .unreachable: return language == .zh ? "设备不可达，请解锁设备并检查 USB 或 Wi-Fi 连接。" : "Device unreachable. Unlock it and check USB or Wi-Fi."
            case .invalid: return language == .zh ? "无法读取设备应用列表，请刷新设备后重试。" : "Cannot read apps. Refresh devices and try again."
            }
        }
        if case UpdateError.http(let code) = error {
            return L10n.text(language, "error.reason.http", String(code))
        }
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain {
            switch ns.code {
            case NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost:
                return L10n.text(language, "error.reason.offline")
            case NSURLErrorTimedOut:
                return L10n.text(language, "error.reason.timeout")
            case NSURLErrorCannotFindHost, NSURLErrorCannotConnectToHost, NSURLErrorDNSLookupFailed:
                return L10n.text(language, "error.reason.unreachable")
            case NSURLErrorBadURL, NSURLErrorUnsupportedURL:
                return L10n.text(language, "error.reason.badURL")
            default:
                break
            }
        }
        if error is DecodingError {
            return L10n.text(language, "error.reason.badFormat")
        }
        return L10n.text(language, "error.reason.unknown")
    }

    func addAltStoreSource(_ input: String) async {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
            message = L10n.text(language, "updateCenter.source.urlRequired")
            return
        }
        do {
            let source: AltStoreSourcePayload = try await fetchJSON(url)
            let item = AppUpdateSource(kind: .altStore, name: source.name.isEmpty ? url.host ?? L10n.text(language, "updateCenter.source.thirdParty") : source.name, url: url.absoluteString)
            if !sources.contains(where: { $0.kind == .altStore && $0.url == item.url }) {
                sources.append(item); saveSources()
            }
            message = L10n.text(language, "updateCenter.source.added", item.name)
        } catch {
            message = L10n.text(language, "updateCenter.source.readFailed", friendlyReason(error))
        }
    }

    func searchGitHub(query: String, page: Int) async throws -> [GitHubRepoHit] {
        var components = URLComponents(string: "https://api.github.com/search/repositories")!
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        components.queryItems = [
            URLQueryItem(name: "q", value: q + " ipa"),
            URLQueryItem(name: "sort", value: "stars"),
            URLQueryItem(name: "order", value: "desc"),
            URLQueryItem(name: "per_page", value: "10"),
            URLQueryItem(name: "page", value: String(max(1, page)))
        ]
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 30
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("IPA-Dispatch", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw UpdateError.http((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        let payload = try JSONDecoder().decode(GitHubSearchPayload.self, from: data)
        return payload.items.map {
            GitHubRepoHit(id: $0.id, fullName: $0.fullName, name: $0.name, owner: $0.owner.login,
                          description: $0.description, stars: $0.stargazersCount,
                          htmlURL: $0.htmlURL, updatedAt: $0.updatedAt)
        }
    }

    func addGitHubSource(repo: String, bundleID: String, appName: String) {
        let trimmed = repo.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "https://github.com/", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard trimmed.split(separator: "/").count == 2 else {
            message = L10n.text(language, "updateCenter.source.repoFormat")
            return
        }
        guard !bundleID.isEmpty else {
            message = L10n.text(language, "updateCenter.source.linkApp")
            return
        }
        if !sources.contains(where: { $0.kind == .gitHub && $0.repo == trimmed && $0.bundleID == bundleID }) {
            sources.append(AppUpdateSource(kind: .gitHub, name: trimmed, repo: trimmed, bundleID: bundleID, appName: appName))
            saveSources()
        }
        message = L10n.text(language, "updateCenter.source.githubAdded", trimmed)
    }

    func removeSource(_ source: AppUpdateSource) {
        sources.removeAll { $0.id == source.id }
        saveSources()
    }

    func scan(deviceID: String?) async {
        guard !isScanning, downloadingUpdateID == nil, !isBatchUpdating else { return }
        installedApps = []
        updates = []
        lastScan = nil
        failedSources = []
        matched = []
        scannedDevice = deviceID
        guard let deviceID, !deviceID.isEmpty else {
            message = L10n.text(language, "updateCenter.scan.deviceRequired")
            appendScanLog(L10n.text(language, "updateCenter.scan.noDevice"))
            return
        }
        isScanning = true
        message = nil
        appendScanLog(L10n.text(language, "updateCenter.scan.begin", deviceID))
        defer {
            isScanning = false
            appendScanLog(L10n.text(language, "updateCenter.scan.finished"))
        }
        do {
            let apps = try await fetchInstalledApps(deviceID: deviceID)
            var seen = Set<String>()
            installedApps = apps.filter { seen.insert($0.bundleID).inserted }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            lastScan = Date()
            appendScanLog(L10n.text(language, "updateCenter.scan.readCount", String(installedApps.count)))
            guard !sources.isEmpty else {
                updates = []
                message = L10n.text(language, "updateCenter.scan.readHint", String(installedApps.count))
                appendScanLog(L10n.text(language, "updateCenter.scan.noSources"))
                return
            }
            var found: [AppUpdate] = []
            for source in sources {
                appendScanLog(L10n.text(language, "updateCenter.scan.checkSource", source.name))
                do {
                    let results: [AppUpdate]
                    switch source.kind {
                    case .altStore: results = try await checkAltStore(source: source)
                    case .gitHub:
                        let candidate = try await checkGitHub(source: source)
                        matched.insert(source.bundleID)
                        results = candidate.map { [$0] } ?? []
                    }
                    for result in results {
                        found.append(result)
                        appendScanLog(L10n.text(language, "updateCenter.scan.found", result.app.name, result.versionLine))
                    }
                } catch {
                    failedSources.insert(source.id)
                    appendScanLog(source.name + " · " + friendlyReason(error))
                }
            }
            updates = Self.merged(found)
            lastScan = Date()
            message = L10n.text(language, "updateCenter.scan.summary", String(installedApps.count), String(updates.count))
            appendScanLog(L10n.text(language, "updateCenter.scan.done", String(updates.count)))
        } catch {
            message = L10n.text(language, "updateCenter.scan.failed", friendlyReason(error))
            appendScanLog(L10n.text(language, "updateCenter.scan.failed", friendlyReason(error))
                + L10n.text(language, "error.rawSuffix", error.localizedDescription))
        }
    }

    func download(_ update: AppUpdate, installAfter: Bool, batch: Bool = false) {
        guard let remote = update.downloadURL else {
            downloadError = L10n.text(language, "updateCenter.download.noIPA")
            return
        }
        if batch {
            downloader?.cancel()
            downloader = nil
            downloadingUpdateID = nil
        } else {
            cancelDownload()
        }
        downloadError = nil
        downloadingUpdateID = update.id
        downloadInstallAfter = installAfter
        downloadProgress = 0
        downloadedBytes = 0
        downloadTotal = 0
        downloadSpeed = 0
        let filename = "\(safeFileName(update.app.name))-\(safeFileName(update.latestVersion)).ipa"
        let destination = Self.downloadsURL.appendingPathComponent(filename)
        let downloader = URLDownloader(destination: destination)
        self.downloader = downloader
        downloader.onProgress = { [weak self] fraction, received, total, speed in
            Task { @MainActor [weak self] in
                guard let self, self.downloadingUpdateID == update.id else { return }
                self.downloadProgress = fraction
                self.downloadedBytes = received
                self.downloadTotal = total
                self.downloadSpeed = speed
            }
        }
        downloader.onFinish = { [weak self] result in
            Task { @MainActor [weak self] in
                guard let self, self.downloadingUpdateID == update.id else { return }
                self.downloader = nil
                self.downloadingUpdateID = nil
                switch result {
                case .success(let url):
                    if self.isBatchUpdating {
                        self.batchURLs.append(url)
                        self.startNextBatch()
                    } else {
                        self.onDownloaded?(url, update, self.downloadInstallAfter)
                    }
                case .failure(let error):
                    if self.isBatchUpdating {
                        if !(error is CancellationError) {
                            self.downloadError = update.app.name + "："
                                + L10n.text(self.language, "updateCenter.download.failed", self.friendlyReason(error))
                            self.appendScanLog(L10n.text(self.language, "updateCenter.download.failed", self.friendlyReason(error))
                                + L10n.text(self.language, "error.rawSuffix", error.localizedDescription))
                        }
                        self.finishBatch()
                    } else if !(error is CancellationError) {
                        self.downloadError = L10n.text(self.language, "updateCenter.download.failed", self.friendlyReason(error))
                        self.appendScanLog(L10n.text(self.language, "updateCenter.download.failed", self.friendlyReason(error))
                            + L10n.text(self.language, "error.rawSuffix", error.localizedDescription))
                    }
                }
            }
        }
        downloader.start(remote)
    }

    func cancelDownload() {
        downloader?.cancel()
        downloader = nil
        downloadingUpdateID = nil
        downloadProgress = 0
        if isBatchUpdating {
            batchCancelled = true
            finishBatch()
        }
    }

    /// Queue selected updates and download them one at a time. Files are
    /// handed to the app model only after the whole batch finishes.
    func upgrade(_ items: [AppUpdate], installAfter: Bool) {
        guard !items.isEmpty, !isBatchUpdating else { return }
        batchQueue = items
        batchURLs = []
        batchTotal = items.count
        batchInstallAfter = installAfter
        batchCancelled = false
        downloadError = nil
        isBatchUpdating = true
        startNextBatch()
    }

    func cancelBatch() {
        batchCancelled = true
        batchQueue.removeAll()
        cancelDownload()
    }

    private func startNextBatch() {
        guard !batchCancelled, !batchQueue.isEmpty else {
            finishBatch()
            return
        }
        let item = batchQueue.removeFirst()
        batchStatus = L10n.text(language, "updateCenter.batch.downloading", String(batchURLs.count + 1), String(batchTotal), item.app.name)
        download(item, installAfter: false, batch: true)
    }

    private func finishBatch() {
        guard isBatchUpdating else { return }
        let urls = batchURLs
        let install = batchInstallAfter && !batchCancelled
        isBatchUpdating = false
        batchStatus = ""
        batchQueue.removeAll()
        batchURLs = []
        if !urls.isEmpty {
            onBatchCompleted?(urls, install)
        }
    }

    private func fetchInstalledApps(deviceID: String) async throws -> [InstalledApp] {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ipa-dispatch-apps-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        _ = try? await Shell.capture("/usr/bin/xcrun", ["devicectl", "device", "info", "apps", "--include-default-apps", "--device", deviceID, "--timeout", "25", "--json-output", url.path])
        guard let data = try? Data(contentsOf:url) else { throw DeviceReadError.unreachable }
        return try Self.decodeApps(data)
    }

    static func decodeApps(_ data:Data) throws -> [InstalledApp] {
        guard let payload = try? JSONDecoder().decode(InstalledAppsPayload.self,from:data) else { throw DeviceReadError.invalid }
        if payload.error?.code == 1011 { throw DeviceReadError.unreachable }
        guard let apps = payload.result?.apps else { throw DeviceReadError.invalid }
        return apps.compactMap { record in
            guard let id = record.bundleIdentifier, !id.isEmpty else { return nil }
            return InstalledApp(bundleID:id,name:record.name ?? id,version:record.version ?? "",bundleVersion:record.bundleVersion ?? "")
        }
    }

    static func merged(_ candidates: [AppUpdate]) -> [AppUpdate] {
        var best: [String:AppUpdate] = [:]
        for candidate in candidates {
            let key = candidate.app.bundleID
            if let previous = best[key], !versionIsNewer(candidate.latestVersion, previous.latestVersion) { continue }
            best[key] = candidate
        }
        return best.values.sorted { $0.app.name.localizedStandardCompare($1.app.name) == .orderedAscending }
    }

    private func checkAltStore(source: AppUpdateSource) async throws -> [AppUpdate] {
        guard let url = URL(string:source.url) else { throw URLError(.badURL) }
        let payload: AltStoreSourcePayload = try await fetchJSON(url)
        matched.formUnion(payload.apps.compactMap(\.bundleIdentifier))
        return Self.candidates(payload, base:url, installed:installedApps, sourceName:source.name)
    }

    static func candidates(_ payload: AltStoreSourcePayload, base: URL, installed: [InstalledApp], sourceName:String) -> [AppUpdate] {
        let byID = Dictionary(installed.map { ($0.bundleID,$0) }, uniquingKeysWith: { first,_ in first })
        return payload.apps.compactMap { app in
            guard let key = app.bundleIdentifier, let local = byID[key], !local.version.isEmpty,
                  let newest = app.versions.max(by:{ versionIsNewer($1.version,$0.version) }),
                  versionIsNewer(newest.version, local.version), !newest.downloadURL.isEmpty,
                  let link = URL(string:newest.downloadURL,relativeTo:base)?.absoluteURL,
                  ["https","http"].contains(link.scheme?.lowercased() ?? "") else { return nil }
            return AppUpdate(app:local, latestVersion:newest.version, downloadURL:link, sourceName:sourceName,
                             sourceKind:.altStore, size:newest.size, notes:newest.localizedDescription ?? app.localizedDescription)
        }
    }

    private func checkGitHub(source: AppUpdateSource) async throws -> AppUpdate? {
        guard !source.repo.isEmpty, let installed = installedApps.first(where: { $0.bundleID == source.bundleID }) else { return nil }
        guard let api = URL(string: "https://api.github.com/repos/\(source.repo)/releases/latest") else { throw URLError(.badURL) }
        var request = URLRequest(url: api)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("IPA-Dispatch", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw UpdateError.http((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
        guard let asset = release.assets.first(where: { $0.name.lowercased().hasSuffix(".ipa") }),
              let download = URL(string: asset.browserDownloadURL) else { return nil }
        let latest = release.tagName.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
        guard !installed.version.isEmpty, versionIsNewer(latest, installed.version) else { return nil }
        return AppUpdate(app: installed, latestVersion: latest, downloadURL: download,
                         sourceName: source.name, sourceKind: .gitHub, size: asset.size, notes: release.body)
    }

    private func fetchJSON<T: Decodable>(_ url: URL) async throws -> T {
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("IPA-Dispatch", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw UpdateError.http((response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

private struct GitHubSearchPayload: Decodable {
    let items: [Repo]
    struct Repo: Decodable {
        let id: Int
        let fullName: String
        let name: String
        let owner: Owner
        let description: String?
        let stargazersCount: Int
        let htmlURL: String
        let updatedAt: String
        enum CodingKeys: String, CodingKey {
            case id, name, owner, description
            case fullName = "full_name"
            case stargazersCount = "stargazers_count"
            case htmlURL = "html_url"
            case updatedAt = "updated_at"
        }
        struct Owner: Decodable { let login: String }
    }
}

private enum UpdateError: LocalizedError {
    case http(Int)
    var errorDescription: String? {
        switch self { case .http(let code): return "HTTP \(code)" }
    }
}

enum DeviceReadError: Error { case unreachable, invalid }

private struct InstalledAppsPayload: Decodable {
    struct Failure: Decodable { let code: Int? }
    let error: Failure?
    struct Result: Decodable { let apps: [App] }
    struct App: Decodable {
        let bundleIdentifier: String?
        let name: String?
        let version: String?
        let bundleVersion: String?
    }
    let result: Result?
}

struct AltStoreSourcePayload: Decodable {
    let name: String
    let apps: [App]
    struct App: Decodable {
        let name: String
        let bundleIdentifier: String?
        let versions: [Version]
        let localizedDescription: String?
    }
    struct Version: Decodable {
        let version: String
        let downloadURL: String
        let size: Int64?
        let localizedDescription: String?
    }
}

private struct GitHubRelease: Decodable {
    let tagName: String
    let body: String?
    let assets: [Asset]
    struct Asset: Decodable {
        let name: String
        let browserDownloadURL: String
        let size: Int64?
        enum CodingKeys: String, CodingKey {
            case name
            case browserDownloadURL = "browser_download_url"
            case size
        }
    }
    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case body, assets
    }
}

private func versionIsNewer(_ lhs: String, _ rhs: String) -> Bool {
    let a = versionParts(lhs), b = versionParts(rhs)
    for i in 0..<max(a.count, b.count) {
        let x = i < a.count ? a[i] : 0
        let y = i < b.count ? b[i] : 0
        if x != y { return x > y }
    }
    return false
}

private func versionParts(_ value: String) -> [Int] {
    value.split(separator: ".").map { part in
        Int(part.prefix { $0.isNumber }) ?? 0
    }
}

private func safeFileName(_ value: String) -> String {
    let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_."))
    return value.unicodeScalars.map { allowed.contains($0) ? String($0) : "_" }.joined()
}
