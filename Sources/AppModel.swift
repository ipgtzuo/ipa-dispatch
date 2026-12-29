import AppKit
import Foundation
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppModel: ObservableObject {
    @Published var items: [IPAItem] = []
    @Published var devices: [DeviceRecord] = []
    @Published var certificates: [CertificateRecord] = []
    @Published var selectedDeviceID: String?
    @Published var selectedCertificateID: UUID?
    @Published var language: AppLanguage
    /// #34 B1：更新中心模型的唯一持有者在这里，语言在此同步（ContentView 侧只读引用）
    let updates = UpdateCenterModel()
    @Published var isInstalling = false
    @Published var showPassword = false
    @Published var showLog = false
    enum Page { case queue, certificates, history, settings, updates }
    @Published var showImport = false
    @Published var railOverride:Bool?
    @Published var showDetails = false
    @Published var addingSource = false
    @Published var showAddSource = false
    @Published var page: Page = .queue {
        didSet {
            if page != .certificates { showImport = false }
            if page != .updates { showAddSource = false }
        }
    }
    func toggleDetails() {
        showDetails.toggle()
        if showDetails { showConsole = false }
    }
    @Published var urlDraft = ""
    var canLeaveQueue: Bool { !isInstalling && !isDownloadingURL && !isImportingCertificate && !showPassword }
    func go(_ destination: Page) {
        guard !isImportingCertificate, !showPassword else { return }
        if (destination == .updates || destination == .certificates) && !canLeaveQueue { return }
        if page == .updates && (updates.isBatchUpdating || updates.downloadingUpdateID != nil) { return }
        page = destination
    }
    @Published var isImportingCertificate = false
    @Published var importError: String?
    @Published var progress: Double = 0
    @Published var log: [LogEntry] = []
    @Published var itemLogs: [UUID: [LogEntry]] = [:]
    @Published var selectedItemIDs: Set<UUID> = []
    @Published var editingItem: IPAItem?
    @Published var error: LocalizedMessage?
    @Published var status: LocalizedMessage
    @Published var currentIndex: Int?
    @Published var isDropTargeted = false
    @Published var passwordPurpose: PasswordPurpose = .install
    @Published var signOnlyOutputDir: URL?
    @Published var showURLDownload = false
    @Published var isDownloadingURL = false
    @Published var urlDownloadError: String?
    @Published var urlDownloadProgress: Double = 0
    @Published var urlDownloadReceived: Int64 = 0
    @Published var urlDownloadTotal: Int64 = 0
    @Published var urlDownloadSpeed: Double = 0
    @Published var urlDownloadFileName = ""
    private var urlDownloader: URLDownloader?
    private var urlDownloadToken = UUID()

    enum PasswordPurpose { case install, signOnly }

    private var installTask: Task<Void, Never>?
    /// 上一次看到的链路，用来感知 USB ↔ Wi-Fi 切换。
    private var lastTransport: [String: String] = [:]
    /// 最近一次 devicectl install 的输出，失败时用来给出可执行的下一步。
    private var lastInstallOutput = ""

    init() {
        let saved = UserDefaults.standard.string(forKey: "appLanguage")
        self.language = AppLanguage(rawValue: saved ?? "") ?? .systemDefault
        self.status = LocalizedMessage("status.ready")
        self.updates.language = self.language
    }

    // MARK: Localization

    func t(_ key: String, _ args: String...) -> String {
        L10n.text(language, key, args: args)
    }

    func t(_ message: LocalizedMessage) -> String {
        L10n.text(language, message)
    }

    func setLanguage(_ language: AppLanguage) {
        self.language = language
        self.updates.language = language
        UserDefaults.standard.set(language.rawValue, forKey: "appLanguage")
    }

    // MARK: Selection

    var selectedDevice: DeviceRecord? {
        devices.first { $0.udid == selectedDeviceID }
    }

    var selectedCertificate: CertificateRecord? {
        certificates.first { $0.id == selectedCertificateID }
    }

    var selectedSignedItems: [IPAItem] {
        items.filter { selectedItemIDs.contains($0.id) && $0.signedURL != nil }
    }

    var selectedSignedCount: Int { selectedSignedItems.count }

    var canInstallSelected: Bool {
        !isInstalling && selectedSignedCount > 0 && (selectedDevice?.connected ?? false)
    }

    var compatibleCertificates: [CertificateRecord] {
        guard let device = selectedDevice else { return certificates }
        return certificates.filter { $0.supports(device.udid) }
    }

    var incompatibleCertificates: [CertificateRecord] {
        guard let device = selectedDevice else { return [] }
        return certificates.filter { !$0.supports(device.udid) }
    }

    var orderedCertificates: [CertificateRecord] {
        let rank = Dictionary(uniqueKeysWithValues: devices.enumerated().map { ($1.udid, $0) })
        return certificates.sorted { a, b in
            let ar = a.provisionedDevices.compactMap { rank[$0] }.min() ?? Int.max
            let br = b.provisionedDevices.compactMap { rank[$0] }.min() ?? Int.max
            if ar != br { return ar < br }
            if a.isBuiltIn != b.isBuiltIn { return !a.isBuiltIn }
            return a.displayName.localizedCaseInsensitiveCompare(b.displayName) == .orderedAscending
        }
    }

    var isReading: Bool { items.contains { $0.status == .reading } }

    var totalSize: Int64 { chosen.reduce(0) { $0 + $1.size } }

    func tr(_ zh: String, _ en: String) -> String { language == .zh ? zh : en }
    var chosen: [IPAItem] { items.filter { selectedItemIDs.contains($0.id) } }
    var filesReady: Bool { !chosen.isEmpty && chosen.allSatisfy { $0.status != .reading && !$0.bundleID.isEmpty } }
    var certReady: Bool {
        guard let cert = selectedCertificate, cert.valid else { return false }
        return selectedDevice.map { cert.supports($0.udid) } ?? true
    }
    var canSignOnly: Bool { !isInstalling && !isDownloadingURL && filesReady && certReady }
    var canInstall: Bool { canSignOnly && selectedDevice?.connected == true }
    func reason(install: Bool) -> String {
        if isInstalling { return t(status) }
        if isDownloadingURL { return t("url.downloading") }
        if items.isEmpty { return tr("请添加 IPA 文件","Add IPA files") }
        if chosen.isEmpty { return tr("请勾选应用","Select applications") }
        if chosen.contains(where: { $0.status == .reading }) { return t("status.reading") }
        if !filesReady { return tr("请取消勾选或移除无效文件","Deselect or remove invalid files") }
        if install && selectedDevice?.connected != true { return t("next.connectDevice") }
        if selectedCertificate?.valid != true { return t("next.selectCert") }
        if !certReady { return t("next.incompatible") }
        return install ? t("install") : t("sign.only.help")
    }
    enum Job { case sign, install, signed, external }
    @Published var stopAfterCurrent = false
    @Published var job: Job = .install
    @Published var retryIDs = Set<UUID>()
    @Published var retryURLs: [URL] = []
    @Published var history = UserDefaults.standard.stringArray(forKey: "dispatch.history.v2") ?? []
    @Published var summary = ""
    @Published var batchCount = 0
    @Published var ordinal = 0
    @Published var showConsole = false
    var retryAvailable: Bool { !retryURLs.isEmpty || items.contains { retryIDs.contains($0.id) } }
    private func beginBatch(_ kind: Job, count: Int) {
        job = kind
        stopAfterCurrent = false
        retryIDs = []
        retryURLs = []
        batchCount = count
        ordinal = 0
        summary = ""
        error = nil
        isInstalling = true
    }
    private func finishBatch(_ names: [String]) {
        let failures = retryURLs.count + retryIDs.count
        let skipped = max(0, names.count - ordinal)
        let success = max(0, ordinal - failures)
        let label = job == .sign ? t("sign.only") : t("install")
        summary = label + " · " + tr("成功 \(success)  失败 \(failures)", "\(success) succeeded  \(failures) failed")
        if skipped > 0 {
            summary += tr("  未执行 \(skipped)", "  \(skipped) skipped")
            progress = Double(ordinal) / Double(names.count)
        }
        let target = job == .sign ? "" : (selectedDevice?.name ?? "")
        let stamp = Date().formatted(date: .abbreviated, time: .standard)
        history.insert([stamp + "  " + target, summary, names.prefix(ordinal).joined(separator: " · ")].joined(separator: "\n"), at: 0)
        history = Array(history.prefix(100))
        UserDefaults.standard.set(history, forKey: "dispatch.history.v2")
        stopAfterCurrent = false
        currentIndex = nil
        isInstalling = false
    }
    func retryFailed() {
        guard !isInstalling else { return }
        if job == .external {
            guard let device = selectedDevice, device.connected else { error = LocalizedMessage("error.device"); return }
            let urls = retryURLs
            guard !urls.isEmpty else { return }
            Task { await runInstallSigned(urls: urls, device: device) }
            return
        }
        selectedItemIDs = retryIDs.intersection(Set(items.map(\.id)))
        switch job {
        case .sign: requestSignOnly()
        case .install: requestInstall()
        case .signed: installSelectedSigned()
        case .external: break
        }
    }
    func addUpdate(_ urls: [URL], install: Bool) {
        guard !isInstalling else { return }
        add(urls)
        guard install else { return }
        let paths = Set(urls.map { $0.standardizedFileURL })
        let ids = Set(items.filter { paths.contains($0.url.standardizedFileURL) }.map(\.id))
        guard !ids.isEmpty else { return }
        selectedItemIDs = ids
        Task {
            while items.contains(where: { ids.contains($0.id) && $0.status == .reading }) {
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            guard selectedItemIDs == ids, !isInstalling, !showPassword else { return }
            requestInstall()
        }
    }

    var batchSizeLabel: String {
        if totalSize >= 1_073_741_824 {
            return String(format: "%.2f GB", Double(totalSize) / 1_073_741_824)
        }
        return String(format: "%.0f MB", Double(totalSize) / 1_048_576)
    }

    var deviceStateLabel: String {
        guard let device = selectedDevice else { return t("device.none") }
        if device.state.lowercased() == "network" { return t("device.network") }
        if !device.connected { return t("device.notConnected") }
        return deviceConnectionText(device)
    }

    /// 设备行副标题：连上没有 + 走的是哪条链路（Wi-Fi / USB）。
    func deviceConnectionText(_ device: DeviceRecord) -> String {
        switch device.transport {
        case "wifi": return t("updateCenter.device.connectedWifi")
        case "usb": return t("updateCenter.device.connectedUsb")
        default: return t("updateCenter.device.connectedUnknown")
        }
    }


    /// 链路显示名（界面可组合：设备行/就绪卡/按钮 help 共用同一份措辞）。
    func transportLabel(_ device: DeviceRecord) -> String {
        switch device.transport {
        case "wifi": return "Wi-Fi"
        case "usb": return "USB"
        default: return t("updateCenter.device.connectedUnknown")
        }
    }

    /// 链路显示名（写日志用）。
    private func linkLabel(_ transport: String) -> String { transportLabel(transport) }

    func transportLabel(_ transport: String) -> String {
        switch transport {
        case "wifi": return "Wi-Fi"
        case "usb": return "USB"
        default: return t("updateCenter.device.connectedUnknown")
        }
    }

    /// devicectl 超时按链路分档：无线要先唤醒设备再建隧道，首包更慢。
    private func installTimeout(for transport: String) -> Int {
        switch transport {
        case "usb": return 600
        default: return 900
        }
    }

    private func devicectlInstall(path: String, device: DeviceRecord, timeout: Int,
                                  env: [String: String], itemID: UUID?) async throws -> Int32 {
        try await ProcessRunner.run(
            executable: "/usr/bin/xcrun",
            arguments: ["devicectl", "--timeout", String(timeout), "device", "install", "app",
                        "--device", device.udid, path],
            environment: env
        ) { [weak self] line, isError in
            DispatchQueue.main.async {
                self?.lastInstallOutput += line + "\n"
                self?.append(.init(text: line, isError: isError), itemID: itemID)
            }
        }
    }

    /// 把 devicectl 的失败原文归到「用户能照做的一步」。
    private func installFailureHint(_ output: String) -> LocalizedMessage? {
        let o = output.lowercased()
        if o.contains("still locked") || o.contains("error 10003") { return LocalizedMessage("install.hint.locked") }
        if o.contains("1016") || o.contains("remotepairingerror") { return LocalizedMessage("install.hint.pairing") }
        // 注意：「error 10003（锁屏）」的前缀就是 "error 1000"，必须带分隔符，否则会把锁屏误判成未找到。
        if o.contains("error 1000 (") || o.contains("was not found") || o.contains("not found") {
            return LocalizedMessage("install.hint.notFound")
        }
        if o.contains("timed out") || o.contains("timeout") { return LocalizedMessage("install.hint.timeout") }
        return nil
    }

    /// 失败时自动收集链路/配对/隧道字段，用户不用自己敲命令。
    private func appendDiagnostics(device: DeviceRecord, env: [String: String], itemID: UUID?) async {
        append(.init(text: t("install.diagnosis.header"), isError: true), itemID: itemID)
        let tmp = NSTemporaryDirectory() + "devicectl-\(UUID().uuidString).json"
        _ = try? await ProcessRunner.run(
            executable: "/usr/bin/xcrun",
            arguments: ["devicectl", "list", "devices", "--json-output", tmp],
            environment: env
        ) { _, _ in }
        var printed = false
        if let data = FileManager.default.contents(atPath: tmp),
           let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let result = root["result"] as? [String: Any],
           let devices = result["devices"] as? [[String: Any]],
           let dev = devices.first(where: {
               (($0["hardwareProperties"] as? [String: Any])?["udid"] as? String) == device.udid
                   || ($0["identifier"] as? String) == device.udid
           }),
           let conn = dev["connectionProperties"] as? [String: Any] {
            for key in ["transportType", "pairingState", "tunnelState", "tunnelTransportProtocol", "tunnelIPAddress"] {
                if let value = conn[key] as? String {
                    append(.init(text: "  \(key): \(value)", isError: false), itemID: itemID)
                }
            }
            printed = true
        }
        try? FileManager.default.removeItem(atPath: tmp)
        if !printed {
            append(.init(text: "  list devices 未返回该设备（可能已断开）", isError: true), itemID: itemID)
        }
        let keys = ["Transport Type", "Pairing State", "Device State", "Tunnel Transport Protocol", "Tunnel IP Address"]
        _ = try? await ProcessRunner.run(
            executable: "/usr/bin/xcrun",
            arguments: ["devicectl", "device", "info", "details", "--device", device.udid],
            environment: env
        ) { [weak self] line, _ in
            guard keys.contains(where: { line.contains($0) }) else { return }
            DispatchQueue.main.async {
                self?.append(.init(text: "  " + line.trimmingCharacters(in: .whitespaces), isError: false), itemID: itemID)
            }
        }
    }

    /// 链路变了要说出来，别让用户以为还走旧链路。
    private func noteTransportChange(_ device: DeviceRecord) -> String {
        let now = device.transport
        let previous = lastTransport[device.udid]
        lastTransport[device.udid] = now
        guard let previous, previous != now else { return "" }
        return "link changed: \(linkLabel(previous)) → \(linkLabel(now))"
    }

    // MARK: Bootstrap

    func bootstrap() async {
        certificates = CertificateStore.load()
        await refreshDevices(selecting: nil)
        restoreSelections()
        updateReadyStatus()
    }

    private func restoreSelections() {
        let savedDevice = UserDefaults.standard.string(forKey: "selectedDeviceID")
        let savedCert = UserDefaults.standard.string(forKey: "selectedCertificateID").flatMap(UUID.init(uuidString:))

        if let savedDevice, devices.contains(where: { $0.udid == savedDevice }) {
            selectedDeviceID = savedDevice
        } else {
            selectedDeviceID = devices.first(where: { $0.connected })?.udid ?? devices.first?.udid
        }

        if let savedCert, certificates.contains(where: { $0.id == savedCert }) {
            selectedCertificateID = savedCert
        }
        normalizeCertificateSelection()
        persistSelections()
    }

    func refreshDevices(selecting preferred: String? = nil) async {
        let refreshed = await DeviceStore.refresh()
        let previous = selectedDeviceID
        devices = mergeDevices(refreshed, withCertificateDevices: certificates)
        if let preferred, devices.contains(where: { $0.udid == preferred }) {
            selectedDeviceID = preferred
        } else if let previous, devices.contains(where: { $0.udid == previous }) {
            selectedDeviceID = previous
        } else {
            selectedDeviceID = devices.first(where: { $0.connected })?.udid ?? devices.first?.udid
        }
        normalizeCertificateSelection()
        persistSelections()
        updateReadyStatus()
    }

    private func mergeDevices(_ refreshed: [DeviceRecord], withCertificateDevices certs: [CertificateRecord]) -> [DeviceRecord] {
        var map = Dictionary(uniqueKeysWithValues: refreshed.map { ($0.udid, $0) })
        for cert in certs where !cert.allDevices {
            for udid in cert.provisionedDevices where map[udid] == nil {
                map[udid] = DeviceRecord(
                    udid: udid,
                    name: "Device \(udid.suffix(4))",
                    state: "disconnected",
                    connected: false,
                    lastSeen: Date.distantPast
                )
            }
        }
        return map.values.sorted {
            if $0.connected != $1.connected { return $0.connected && !$1.connected }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    private func normalizeCertificateSelection() {
        guard let device = selectedDevice else {
            if selectedCertificateID == nil { selectedCertificateID = certificates.first?.id }
            return
        }
        if let selected = selectedCertificate, selected.supports(device.udid) { return }
        selectedCertificateID = certificates.first(where: { $0.supports(device.udid) && $0.valid })?.id
            ?? certificates.first(where: { $0.supports(device.udid) })?.id
    }

    func selectDevice(_ id: String) {
        guard !isInstalling, devices.contains(where: { $0.udid == id }) else { return }
        selectedDeviceID = id
        normalizeCertificateSelection()
        persistSelections()
        error = nil
        updateReadyStatus()
    }

    func selectCertificate(_ id: UUID) {
        guard !isInstalling else { return }
        guard let cert = certificates.first(where: { $0.id == id }) else { return }
        selectedCertificateID = id
        if let device = selectedDevice, !cert.supports(device.udid) {
            if let matching = devices.first(where: { cert.supports($0.udid) && $0.connected })
                ?? devices.first(where: { cert.supports($0.udid) }) {
                selectedDeviceID = matching.udid
            } else {
                error = LocalizedMessage("error.incompatible")
            }
        }
        persistSelections()
        updateReadyStatus()
    }

    private func persistSelections() {
        UserDefaults.standard.set(selectedDeviceID, forKey: "selectedDeviceID")
        UserDefaults.standard.set(selectedCertificateID?.uuidString, forKey: "selectedCertificateID")
    }

    // MARK: Certificate management

    func importCertificate(p12: URL, profile: URL, name: String, password: String) async {
        isImportingCertificate = true
        importError = nil
        do {
            let record = try await CertificateStore.importCertificate(
                p12: p12,
                profileURL: profile,
                displayName: name,
                password: password
            )
            certificates = CertificateStore.load()
            devices = mergeDevices(DeviceStore.known(), withCertificateDevices: certificates)
            if let matching = devices.first(where: { record.supports($0.udid) && $0.connected })
                ?? devices.first(where: { record.supports($0.udid) }) {
                selectedDeviceID = matching.udid
            }
            selectedCertificateID = record.id
            persistSelections()
            showImport = false
            page = .certificates
            importError = nil
            updateReadyStatus()
        } catch {
            importError = error.localizedDescription
        }
        isImportingCertificate = false
    }

    func deleteCertificate(_ record: CertificateRecord) {
        guard !record.isBuiltIn else { return }
        CertificateStore.delete(record)
        certificates = CertificateStore.load()
        if selectedCertificateID == record.id {
            selectedCertificateID = nil
            normalizeCertificateSelection()
        }
        devices = mergeDevices(DeviceStore.known(), withCertificateDevices: certificates)
        persistSelections()
        updateReadyStatus()
    }

    func openCertificateManager() {
        guard canLeaveQueue, page != .updates else { return }
        page = .certificates
    }

    func openImportCertificate() {
        importError = nil
        guard canLeaveQueue, page != .updates else { return }
        page = .certificates
        showImport = true
    }

    // MARK: IPA list

    func chooseFiles() {
        guard !isInstalling else { return }
        let panel = NSOpenPanel()
        panel.title = t("choose")
        panel.prompt = t("common.add")
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [UTType(filenameExtension: "ipa") ?? .data]
        if panel.runModal() == .OK {
            add(panel.urls)
        }
    }

    func startURLDownload(_ raw: String) {
        guard !isInstalling, !isDownloadingURL else { return }
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.lowercased().hasPrefix("http://") && !text.lowercased().hasPrefix("https://") {
            text = "https://" + text
        }
        guard let url = URL(string: text),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https",
              url.host != nil else {
            urlDownloadError = t("error.url")
            return
        }
        let name = (url.lastPathComponent.removingPercentEncoding ?? url.lastPathComponent)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard name.lowercased().hasSuffix(".ipa"), !name.isEmpty else {
            urlDownloadError = t("error.url")
            return
        }
        let downloads = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Downloads/IPA Dispatch Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: downloads, withIntermediateDirectories: true)
        var dest = downloads.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: dest.path) {
            let base = dest.deletingPathExtension().lastPathComponent
            dest = downloads.appendingPathComponent("\(base)-\(Int(Date().timeIntervalSince1970)).ipa")
        }

        let token = UUID()
        urlDownloadToken = token
        urlDownloadError = nil
        urlDownloadProgress = 0
        urlDownloadReceived = 0
        urlDownloadTotal = 0
        urlDownloadSpeed = 0
        urlDownloadFileName = dest.lastPathComponent
        isDownloadingURL = true

        let downloader = URLDownloader(destination: dest)
        downloader.onProgress = { [weak self] fraction, received, total, speed in
            DispatchQueue.main.async {
                guard let self, self.urlDownloadToken == token else { return }
                self.urlDownloadProgress = fraction
                self.urlDownloadReceived = received
                self.urlDownloadTotal = total
                self.urlDownloadSpeed = speed
            }
        }
        downloader.onFinish = { [weak self] result in
            DispatchQueue.main.async {
                guard let self, self.urlDownloadToken == token else { return }
                self.isDownloadingURL = false
                self.urlDownloader = nil
                switch result {
                case .success(let file):
                    self.showURLDownload = false
                    self.urlDraft = ""
                    self.add([file])
                    self.status = LocalizedMessage("status.reading")
                case .failure(let error):
                    if error is CancellationError {
                        self.urlDownloadError = nil
                    } else {
                        self.urlDownloadError = error.localizedDescription
                    }
                }
            }
        }
        urlDownloader = downloader
        downloader.start(url)
    }

    func cancelURLDownload() {
        urlDownloadToken = UUID()
        urlDownloader?.cancel()
        urlDownloader = nil
        isDownloadingURL = false
        urlDownloadProgress = 0
        urlDownloadReceived = 0
        urlDownloadTotal = 0
        urlDownloadSpeed = 0
        urlDownloadFileName = ""
        urlDownloadError = nil
    }

    func chooseICloudFiles() {
        guard !isInstalling else { return }
        let panel = NSOpenPanel()
        panel.title = t("icloud.import")
        panel.prompt = t("common.add")
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [UTType(filenameExtension: "ipa") ?? .data]
        let drive = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs", isDirectory: true)
        if FileManager.default.fileExists(atPath: drive.path) {
            panel.directoryURL = drive
        }
        if panel.runModal() == .OK {
            add(panel.urls)
        }
    }

    func add(_ urls: [URL]) {
        guard !isInstalling else { return }
        let existing = Set(items.map { $0.url.standardizedFileURL.path })
        var addedAny = false
        for url in urls {
            let normalized = url.standardizedFileURL
            guard normalized.pathExtension.lowercased() == "ipa",
                  !existing.contains(normalized.path),
                  !items.contains(where: { $0.url.standardizedFileURL == normalized }) else { continue }
            let item = IPAItem(url: normalized)
            items.append(item)
            selectedItemIDs.insert(item.id)
            summary = ""
            addedAny = true
            Task {
                let inspected = await IPAInspector.inspect(normalized, id: item.id)
                if let index = items.firstIndex(where: { $0.id == inspected.id }) {
                    items[index] = inspected
                }
                updateReadyStatus()
            }
        }
        if addedAny {
            error = nil
            status = LocalizedMessage("status.reading")
        }
    }

    func remove(_ item: IPAItem) {
        guard !isInstalling else { return }
        items.removeAll { $0.id == item.id }
        itemLogs.removeValue(forKey: item.id)
        summary = ""
        selectedItemIDs.remove(item.id)
        if editingItem?.id == item.id { editingItem = nil }
        updateReadyStatus()
    }

    func clear() {
        guard !isInstalling else { return }
        summary = ""
        error = nil
        retryIDs = []
        retryURLs = []
        items.removeAll()
        itemLogs.removeAll()
        selectedItemIDs.removeAll()
        editingItem = nil
        progress = 0
        updateReadyStatus()
    }

    private func updateReadyStatus() {
        if items.isEmpty {
            status = LocalizedMessage(selectedDevice?.connected == true ? "status.ready" : "status.connect")
            return
        }
        if isReading {
            status = LocalizedMessage("status.reading")
            return
        }
        if items.contains(where: { $0.status == .failed }) {
            status = LocalizedMessage("status.someFailedRead")
            return
        }
        status = items.count == 1
            ? LocalizedMessage("status.packageReady")
            : LocalizedMessage("status.packagesReady", String(items.count))
    }

    // MARK: Install

    func requestInstall() {
        guard !isInstalling else { return }
        guard let device = selectedDevice, device.connected else {
            error = LocalizedMessage("error.device")
            showLog = true
            append(.init(text: t("wifi.guide.title"), isError: true), itemID: nil)
            append(.init(text: t("wifi.guide.step1"), isError: false), itemID: nil)
            append(.init(text: t("wifi.guide.step2"), isError: false), itemID: nil)
            append(.init(text: t("wifi.guide.step3"), isError: false), itemID: nil)
            append(.init(text: t("wifi.guide.footer"), isError: false), itemID: nil)
            return
        }
        guard let cert = selectedCertificate, cert.valid, cert.supports(device.udid) else {
            error = LocalizedMessage(certificates.isEmpty ? "error.profile" : "error.incompatible")
            return
        }
        guard !chosen.isEmpty else {
            error = LocalizedMessage("error.noPackages")
            return
        }
        if let insufficient = insufficientDiskMessage() {
            error = LocalizedMessage("error.disk", insufficient)
            return
        }
        guard filesReady else {
            error = LocalizedMessage("error.reading")
            return
        }
        error = nil
        passwordPurpose = .install
        showPassword = true
    }

    func requestSignOnly() {
        guard !isInstalling else { return }
        guard let cert = selectedCertificate, cert.valid else {
            error = LocalizedMessage(certificates.isEmpty ? "error.profile" : "error.incompatible")
            return
        }
        if let device = selectedDevice, !cert.supports(device.udid) {
            error = LocalizedMessage("error.incompatible")
            return
        }
        guard !chosen.isEmpty else {
            error = LocalizedMessage("error.noPackages")
            return
        }
        guard filesReady else {
            error = LocalizedMessage("error.reading")
            return
        }
        let panel = NSOpenPanel()
        panel.title = t("sign.chooseOutput")
        panel.prompt = t("common.done")
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads", isDirectory: true)
        guard panel.runModal() == .OK, let dir = panel.url else { return }
        signOnlyOutputDir = dir
        error = nil
        passwordPurpose = .signOnly
        showPassword = true
    }

    func chooseSignedIPAFiles() {
        guard !isInstalling else { return }
        guard let device = selectedDevice, device.connected else {
            error = LocalizedMessage("error.device")
            return
        }
        let panel = NSOpenPanel()
        panel.title = t("install.signed")
        panel.prompt = t("install")
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [UTType(filenameExtension: "ipa") ?? .data]
        guard panel.runModal() == .OK else { return }
        let urls = panel.urls
        guard !urls.isEmpty else { return }
        Task { [weak self] in
            await self?.runInstallSigned(urls: urls, device: device)
        }
    }

    func submitPassword(_ password: String) {
        switch passwordPurpose {
        case .install:
            beginInstall(password: password)
        case .signOnly:
            beginSignOnly(password: password)
        }
    }

    private func beginSignOnly(password: String) {
        let trimmed = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            error = LocalizedMessage("error.password")
            return
        }
        guard !isInstalling, let dir = signOnlyOutputDir else { return }
        showPassword = false
        error = nil
        installTask = Task { [weak self] in
            await self?.runSignOnly(password: trimmed, outputDir: dir)
        }
    }

    private func runSignOnly(password: String, outputDir: URL) async {
        let targets = chosen
        guard let cert = selectedCertificate, !targets.isEmpty else { return }
        guard !isInstalling else { return }
        beginBatch(.sign, count: targets.count)
        defer { finishBatch(targets.map(\.name)) }
        showLog = true
        append(.init(text: "── " + Date().formatted(), isError: false))

        progress = 0
        currentIndex = nil
        status = LocalizedMessage("status.preparing")

        var env = ProcessInfo.processInfo.environment
        let basePath = "/usr/bin:/bin:/usr/sbin:/sbin"
        env["PATH"] = (env["PATH"].map { "\(basePath):\($0)" }) ?? basePath
        env["P12_PASSWORD"] = password

        if let device = selectedDevice, !cert.supports(device.udid) {
            error = LocalizedMessage("error.incompatible")
            isInstalling = false
            return
        }
        let udid = selectedDevice?.udid
            ?? cert.provisionedDevices.first
            ?? "00000000-0000000000000000"
        var failed = 0

        for (offset, item) in targets.enumerated() {
            if stopAfterCurrent { break }
            ordinal = offset + 1
            guard let index = items.firstIndex(where: { $0.id == item.id }) else { continue }
            currentIndex = index
            items[index].status = .running
            items[index].message = nil

            status = LocalizedMessage("status.signingPackage", item.name)
            progress = Double(offset) / Double(targets.count)
            append(.init(text: "── sign only \(offset + 1)/\(targets.count)  \(item.url.lastPathComponent)", isError: false), itemID: item.id)

            let base = item.url.deletingPathExtension().lastPathComponent
            let out = outputDir.appendingPathComponent("\(base)-signed.ipa")
            let arguments = [
                AppPaths.signer.path,
                "-i", item.url.path,
                "-c", cert.p12URL.path,
                "-m", cert.profileURL.path,
                "-u", udid,
                "-o", out.path,
                "--no-install",
                "--cleanup"
            ]

            var exitCode: Int32 = 1
            do {
                exitCode = try await ProcessRunner.run(
                    executable: "/bin/zsh",
                    arguments: arguments,
                    environment: env
                ) { [weak self] line, isError in
                    DispatchQueue.main.async {
                        self?.append(.init(text: line, isError: isError), itemID: item.id)
                    }
                }
            } catch {
                append(.init(text: "Failed to launch signer: \(error.localizedDescription)", isError: true), itemID: item.id)
            }

            if exitCode == 0 {
                items[index].status = .signed
                items[index].signedURL = out
                items[index].message = out.path
                status = LocalizedMessage("status.signed", out.lastPathComponent)
            } else {
                failed += 1
                retryIDs.insert(items[index].id)
                items[index].status = .failed
                items[index].message = t("status.failed", String(exitCode))
                status = LocalizedMessage("status.failed", String(exitCode))
            }
            progress = Double(offset + 1) / Double(targets.count)
        }

        currentIndex = nil
        isInstalling = false
        if failed == 0 {
            status = LocalizedMessage("status.allSigned", String(targets.count))
            progress = 1
        } else {
            status = LocalizedMessage("status.finishedFailed", String(failed))
        }
    }

    func toggleSelection(_ id: UUID) {
        guard !isInstalling else { return }
        if selectedItemIDs.contains(id) { selectedItemIDs.remove(id) }
        else { selectedItemIDs.insert(id) }
    }

    func beginRename(_ item: IPAItem) {
        editingItem = item
    }

    func renameItem(id: UUID, name: String) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        items[index].name = trimmed
        editingItem = nil
    }

    func installSelectedSigned() {
        guard !isInstalling else { return }
        guard let device = selectedDevice, device.connected else {
            error = LocalizedMessage("error.device")
            return
        }
        let ids = selectedItemIDs.filter { id in
            items.first(where: { $0.id == id })?.signedURL != nil
        }
        guard !ids.isEmpty else {
            error = LocalizedMessage("error.noSigned")
            return
        }
        installTask = Task { [weak self] in
            await self?.runInstallSignedItems(ids: Array(ids), device: device)
        }
    }

    func installSigned(_ item: IPAItem) {
        guard !isInstalling, item.signedURL != nil else { return }
        guard let device = selectedDevice, device.connected else {
            error = LocalizedMessage("error.device")
            return
        }
        selectedItemIDs.insert(item.id)
        installTask = Task { [weak self] in
            await self?.runInstallSignedItems(ids: [item.id], device: device)
        }
    }

    private func runInstallSignedItems(ids: [UUID], device: DeviceRecord) async {
        let targets = items.filter { ids.contains($0.id) && $0.signedURL != nil }
        guard !targets.isEmpty else { return }
        guard !isInstalling else { return }
        beginBatch(.signed, count: targets.count)
        defer { finishBatch(targets.map(\.name)) }
        progress = 0
        status = LocalizedMessage("status.preparing")
        var failed = 0
        var env = ProcessInfo.processInfo.environment
        let basePath = "/usr/bin:/bin:/usr/sbin:/sbin"
        env["PATH"] = (env["PATH"].map { "\(basePath):\($0)" }) ?? basePath

        for (i, target) in targets.enumerated() {
            if stopAfterCurrent { break }
            ordinal = i + 1
            guard let index = items.firstIndex(where: { $0.id == target.id }),
                  let signed = items[index].signedURL else { continue }
            currentIndex = index
            items[index].status = .installing
            items[index].message = nil
            itemLogs[target.id] = []
            status = LocalizedMessage("status.installingPackage", items[index].name)
            progress = Double(i) / Double(targets.count)
            append(.init(text: "── install signed \(i+1)/\(targets.count)  \(signed.lastPathComponent)", isError: false), itemID: target.id)
            let timeout = installTimeout(for: device.transport)
            let change = noteTransportChange(device)
            if !change.isEmpty { append(.init(text: change, isError: false), itemID: target.id) }
            append(.init(text: "link: \(linkLabel(device.transport)) · timeout \(timeout)s", isError: false), itemID: target.id)
            var code: Int32 = 1
            do {
                code = try await devicectlInstall(path: signed.path, device: device, timeout: timeout, env: env, itemID: target.id)
                if code != 0 {
                    append(.init(text: t("install.retry", linkLabel(device.transport), String(timeout)), isError: false), itemID: target.id)
                    code = try await devicectlInstall(path: signed.path, device: device, timeout: timeout, env: env, itemID: target.id)
                }
            } catch {
                append(.init(text: "Failed to launch devicectl: \(error.localizedDescription)", isError: true), itemID: target.id)
            }
            if code != 0 { await appendDiagnostics(device: device, env: env, itemID: target.id) }
            if code == 0 {
                items[index].status = .installed
                items[index].message = signed.path
            } else {
                failed += 1
                retryIDs.insert(items[index].id)
                items[index].status = .failed
                items[index].message = t("status.failed", String(code))
            }
            progress = Double(i + 1) / Double(targets.count)
        }
        currentIndex = nil
        isInstalling = false
        status = failed == 0
            ? LocalizedMessage("status.installed")
            : LocalizedMessage("status.finishedFailed", String(failed))
    }

    private func runInstallSigned(urls: [URL], device: DeviceRecord) async {
        guard !isInstalling else { return }
        beginBatch(.external, count: urls.count)
        defer { finishBatch(urls.map(\.lastPathComponent)) }
        showLog = true
        append(.init(text: "── " + Date().formatted(), isError: false))

        progress = 0
        status = LocalizedMessage("status.preparing")

        var env = ProcessInfo.processInfo.environment
        let basePath = "/usr/bin:/bin:/usr/sbin:/sbin"
        env["PATH"] = (env["PATH"].map { "\(basePath):\($0)" }) ?? basePath
        var failed = 0

        for (index, url) in urls.enumerated() {
            if stopAfterCurrent { break }
            ordinal = index + 1
            currentIndex = nil
            status = LocalizedMessage("status.installingPackage", url.lastPathComponent)
            progress = Double(index) / Double(urls.count)
            append(.init(text: "── install signed \(index + 1)/\(urls.count)  \(url.lastPathComponent)", isError: false), itemID: nil)
            let timeout = installTimeout(for: device.transport)
            let change = noteTransportChange(device)
            if !change.isEmpty { append(.init(text: change, isError: false), itemID: nil) }
            append(.init(text: "link: \(linkLabel(device.transport)) · timeout \(timeout)s", isError: false), itemID: nil)
            var code: Int32 = 1
            lastInstallOutput = ""
            do {
                code = try await devicectlInstall(path: url.path, device: device, timeout: timeout, env: env, itemID: nil)
                if code != 0, let hint = installFailureHint(lastInstallOutput) {
                    append(.init(text: t(hint.key), isError: true), itemID: nil)
                }
                if code != 0 {
                    append(.init(text: t("install.retry", linkLabel(device.transport), String(timeout)), isError: false), itemID: nil)
                    lastInstallOutput = ""
                    code = try await devicectlInstall(path: url.path, device: device, timeout: timeout, env: env, itemID: nil)
                }
            } catch {
                append(.init(text: "Failed to launch devicectl: \(error.localizedDescription)", isError: true), itemID: nil)
            }
            if code != 0, let hint = installFailureHint(lastInstallOutput) {
                append(.init(text: t(hint.key), isError: true), itemID: nil)
            }
            if code != 0 { await appendDiagnostics(device: device, env: env, itemID: nil) }
            if code != 0 { failed += 1; retryURLs.append(url) }
            progress = Double(index + 1) / Double(urls.count)
        }
        currentIndex = nil
        isInstalling = false
        status = failed == 0
            ? LocalizedMessage("status.installed")
            : LocalizedMessage("status.finishedFailed", String(failed))
    }

    private func insufficientDiskMessage() -> String? {
        let needed = chosen.reduce(Int64(0)) { $0 + max($1.size, 0) }
        guard needed > 0 else { return nil }
        let volume = (chosen.first?.url ?? URL(fileURLWithPath: "/"))
        guard let free = try? volume.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
            .volumeAvailableCapacityForImportantUsage else { return nil }
        // Extraction + signed IPA + install cache: reserve two times the source.
        let required = needed * 2
        guard free < required else { return nil }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useGB, .useMB]
        return "\(formatter.string(fromByteCount: needed)) source, \(formatter.string(fromByteCount: free)) free; \(formatter.string(fromByteCount: required)) required"
    }

    func beginInstall(password: String) {
        let trimmed = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            error = LocalizedMessage("error.password")
            return
        }
        guard !isInstalling else { return }
        showPassword = false
        error = nil
        installTask = Task { [weak self] in
            await self?.runInstall(password: trimmed)
        }
    }

    private func runInstall(password: String) async {
        let targets = chosen
        guard let device = selectedDevice, let cert = selectedCertificate, !targets.isEmpty else { return }

        guard !isInstalling else { return }
        beginBatch(.install, count: targets.count)
        defer { finishBatch(targets.map(\.name)) }
        showLog = true
        append(.init(text: "── " + Date().formatted(), isError: false))

        progress = 0
        currentIndex = nil
        status = LocalizedMessage("status.preparing")

        var env = ProcessInfo.processInfo.environment
        let basePath = "/usr/bin:/bin:/usr/sbin:/sbin"
        env["PATH"] = (env["PATH"].map { "\(basePath):\($0)" }) ?? basePath
        env["P12_PASSWORD"] = password

        var failedCount = 0
        for (offset, item) in targets.enumerated() {
            if stopAfterCurrent { break }
            ordinal = offset + 1
            guard let index = items.firstIndex(where: { $0.id == item.id }) else { continue }
            currentIndex = index
            items[index].status = .running
            items[index].message = nil

            status = LocalizedMessage("status.signingPackage", item.name)
            progress = Double(offset) / Double(targets.count)
            append(.init(text: "── \(offset + 1)/\(targets.count)  \(item.url.lastPathComponent)", isError: false), itemID: item.id)

            // 签名与安装拆开：签名脚本自带的安装段只允许 USB，纯 Wi-Fi（localNetwork）
            // 会被它直接拒绝；devicectl install 本身在 Wi-Fi 下可用。这里用 --no-install
            // 只签名，再走按链路分档超时/重试/诊断的 devicectlInstall。
            let base = item.url.deletingPathExtension().lastPathComponent
            let signedDir = FileManager.default.temporaryDirectory
                .appendingPathComponent("ipadispatch-signed-\(UUID().uuidString)", isDirectory: true)
            try? FileManager.default.createDirectory(at: signedDir, withIntermediateDirectories: true)
            let signedOut = signedDir.appendingPathComponent("\(base)-signed.ipa")
            let arguments = [
                AppPaths.signer.path,
                "-i", item.url.path,
                "-c", cert.p12URL.path,
                "-m", cert.profileURL.path,
                "-u", device.udid,
                "-o", signedOut.path,
                "--no-install",
                "--cleanup"
            ]

            var exitCode: Int32 = 1
            do {
                exitCode = try await ProcessRunner.run(
                    executable: "/bin/zsh",
                    arguments: arguments,
                    environment: env
                ) { [weak self] line, isError in
                    DispatchQueue.main.async {
                        self?.handle(line: line, isError: isError, index: index)
                    }
                }
            } catch {
                append(.init(text: "Failed to launch signer: \(error.localizedDescription)", isError: true), itemID: item.id)
            }

            if exitCode == 0 {
                items[index].status = .installing
                progress = (Double(offset) + 0.5) / Double(targets.count)
                status = LocalizedMessage("status.installingPackage", item.name)
                let timeout = installTimeout(for: device.transport)
                let change = noteTransportChange(device)
                if !change.isEmpty { append(.init(text: change, isError: false), itemID: item.id) }
                append(.init(text: "link: \(linkLabel(device.transport)) · timeout \(timeout)s", isError: false), itemID: item.id)
                var code: Int32 = 1
                lastInstallOutput = ""
                do {
                    code = try await devicectlInstall(path: signedOut.path, device: device, timeout: timeout, env: env, itemID: item.id)
                    if code != 0, let hint = installFailureHint(lastInstallOutput) {
                        append(.init(text: t(hint.key), isError: true), itemID: item.id)
                    }
                    if code != 0 {
                        append(.init(text: t("install.retry", linkLabel(device.transport), String(timeout)), isError: false), itemID: item.id)
                        lastInstallOutput = ""
                        code = try await devicectlInstall(path: signedOut.path, device: device, timeout: timeout, env: env, itemID: item.id)
                    }
                } catch {
                    append(.init(text: "Failed to launch devicectl: \(error.localizedDescription)", isError: true), itemID: item.id)
                }
                if code != 0, let hint = installFailureHint(lastInstallOutput) {
                    append(.init(text: t(hint.key), isError: true), itemID: item.id)
                }
                if code != 0 { await appendDiagnostics(device: device, env: env, itemID: item.id) }
                if code == 0 {
                    items[index].status = .done
                    status = LocalizedMessage("status.installed")
                } else {
                    exitCode = code
                }
            }
            if exitCode != 0 {
                failedCount += 1
                retryIDs.insert(items[index].id)
                items[index].status = .failed
                items[index].message = t("status.failed", String(exitCode))
                status = LocalizedMessage("status.failed", String(exitCode))
            }
            try? FileManager.default.removeItem(at: signedDir)
            progress = Double(offset + 1) / Double(targets.count)
        }

        currentIndex = nil
        isInstalling = false
        if failedCount == 0 {
            status = LocalizedMessage("status.allInstalled")
            progress = 1
        } else {
            status = LocalizedMessage("status.finishedFailed", String(failedCount))
        }
        await refreshDevices(selecting: device.udid)
    }

    private func handle(line: String, isError: Bool, index: Int) {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let entry = LogEntry(text: trimmed, isError: isError)
        let itemID = index < items.count ? items[index].id : nil
        append(entry, itemID: itemID)

        if trimmed.hasPrefix("Installed bundle ID: ") {
            let installed = String(trimmed.dropFirst("Installed bundle ID: ".count))
            guard index < items.count else { return }
            items[index].installedBundleID = installed
            if installed != items[index].bundleID {
                items[index].copiedForConflict = true
                items[index].message = t("sideCopy", installed)
            }
        }
        if trimmed.hasPrefix("Trying bundle ID: ") {
            guard index < items.count else { return }
            let trying = String(trimmed.dropFirst("Trying bundle ID: ".count))
            items[index].message = t("trying", trying)
        }
        if isError && trimmed.localizedCaseInsensitiveContains("error") {
            error = LocalizedMessage("error.signer", trimmed)
        }
    }

    private func append(_ entry: LogEntry, itemID: UUID? = nil) {
        log.append(entry)
        if log.count > 700 {
            log.removeFirst(log.count - 700)
        }
        guard let itemID else { return }
        var entries = itemLogs[itemID] ?? []
        entries.append(entry)
        if entries.count > 400 {
            entries.removeFirst(entries.count - 400)
        }
        itemLogs[itemID] = entries
    }
}
