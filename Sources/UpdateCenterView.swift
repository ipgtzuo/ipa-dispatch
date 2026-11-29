import SwiftUI

private enum UCPalette {
    static let bg = Color(red: 0.055, green: 0.062, blue: 0.075)
    static let panel = Color(red: 0.086, green: 0.094, blue: 0.110)
    static let panelHi = Color(red: 0.118, green: 0.128, blue: 0.148)
    static let line = Color.white.opacity(0.07)
    static let text = Color.white.opacity(0.92)
    static let dim = Color.white.opacity(0.55)
    static let faint = Color.white.opacity(0.35)
    static let mint = Color(red: 0.36, green: 0.90, blue: 0.76)
    static let amber = Color(red: 1.0, green: 0.71, blue: 0.33)
    static let rose = Color(red: 1.0, green: 0.42, blue: 0.42)
    static let violet = Color(red: 0.62, green: 0.60, blue: 1.0)
    static let sky = Color(red: 0.42, green: 0.72, blue: 1.0)
}

struct UpdateCenterView: View {
    @ObservedObject var updates: UpdateCenterModel
    @ObservedObject var appModel: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var showAddSource = false
    @State private var selectedUpdateIDs: Set<UUID> = []
    @State private var query = ""
    @State private var onlyUpdates = false
    @State private var didAutoScan = false

    private var selectedUpdates: [AppUpdate] {
        updates.updates.filter { selectedUpdateIDs.contains($0.id) }
    }

    private var allSelected: Bool {
        !updates.updates.isEmpty && selectedUpdateIDs.count == updates.updates.count
    }

    private var installable: Bool {
        appModel.selectedDevice?.connected == true && appModel.selectedCertificate != nil
    }

    private var updateMap: [String: AppUpdate] {
        Dictionary(uniqueKeysWithValues: updates.updates.map { ($0.app.bundleID, $0) })
    }

    private var filteredApps: [InstalledApp] {
        var apps = updates.installedApps
        if onlyUpdates { apps = apps.filter { updateMap[$0.bundleID] != nil } }
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return apps }
        return apps.filter {
            $0.name.lowercased().contains(q) || $0.bundleID.lowercased().contains(q)
        }
    }

    private var updateCount: Int {
        updates.updates.count
    }

    var body: some View {
        HStack(spacing: 0) {
            sourceSidebar
            Divider()
            mainPane
        }
        .frame(width: 1040, height: 680)
        .preferredColorScheme(.dark)
        .background(UCPalette.bg)
        .task {
            guard !didAutoScan else { return }
            didAutoScan = true
            try? await Task.sleep(nanoseconds: 350_000_000)
            let id = appModel.selectedDevice?.udid
                ?? appModel.devices.first(where: { $0.connected })?.udid
                ?? appModel.devices.first?.udid
            guard let id else {
                updates.appendScanLog("自动扫描失败：没有可用设备")
                return
            }
            await updates.scan(deviceID: id)
        }
        .onChange(of: updates.updates) { _, newValue in
            let ids = Set(newValue.map(\.id))
            selectedUpdateIDs.formIntersection(ids)
        }
        .sheet(isPresented: $showAddSource) {
            AddUpdateSourceView(updates: updates, appModel: appModel)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(LinearGradient(colors: [UCPalette.sky, UCPalette.violet],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 34, height: 34)
                Image(systemName: "square.stack.3d.up.forward.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.black.opacity(0.82))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("应用更新")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(UCPalette.text)
                Text("匹配 · 检测 · 下载 · 安装")
                    .font(.system(size: 10.5))
                    .foregroundStyle(UCPalette.dim)
            }
            Spacer()
            Text("v1.0")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(UCPalette.faint)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    private var sourceSidebar: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    deviceSection
                    sourceSection
                    optionsSection
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            Spacer(minLength: 8)
            VStack(spacing: 7) {
                Button {
                    Task { await updates.scan(deviceID: appModel.selectedDevice?.udid) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: updates.isScanning ? "stop.fill" : "arrow.triangle.2.circlepath")
                            .font(.system(size: 11, weight: .bold))
                        Text(updates.isScanning ? "扫描中…" : "扫描手机并匹配")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 9).fill(UCPalette.mint.opacity(0.22)))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(UCPalette.mint.opacity(0.55), lineWidth: 1))
                    .foregroundStyle(UCPalette.mint)
                }
                .buttonStyle(.plain)
                .disabled(updates.isScanning || appModel.selectedDevice == nil)
                HStack(spacing: 6) {
                    Circle().fill(updates.isScanning ? UCPalette.amber : UCPalette.mint)
                        .frame(width: 5, height: 5)
                    Text(updates.isScanning ? "正在扫描…" : "\(updates.installedApps.count) 个已安装 App")
                        .font(.system(size: 9.5))
                        .foregroundStyle(UCPalette.faint)
                    Spacer()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .frame(width: 312)
        .background(UCPalette.panel)
    }

    private var deviceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("设备", systemImage: "iphone.gen3")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            if appModel.devices.isEmpty {
                Text("未发现设备")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            } else {
                ForEach(appModel.devices) { device in
                    Button {
                        appModel.selectDevice(device.udid)
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(device.connected ? Color.green : Color.secondary.opacity(0.35))
                                .frame(width: 6, height: 6)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(device.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(appModel.selectedDeviceID == device.udid ? .primary : .secondary)
                                    .lineLimit(1)
                                Text(device.connected ? "已连接" : "未连接")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.tertiary)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(appModel.selectedDeviceID == device.udid ? Color.primary.opacity(0.07) : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var sourceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Label("来源", systemImage: "link")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Button { showAddSource = true } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "plus").font(.system(size: 9, weight: .bold))
                        Text("添加").font(.system(size: 10.5, weight: .medium))
                    }
                    .foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
            }
            Text("\(updates.sources.count) 个来源 · 内置源 + GitHub")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
            if updates.sources.isEmpty {
                Text("还没有更新源，点「添加」或右下角「添加来源」。")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(updates.sources) { source in
                    sourceRow(source)
                }
            }
        }
    }

    private var optionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("选项", systemImage: "slider.horizontal.3")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            Toggle("只看可更新", isOn: $onlyUpdates)
                .toggleStyle(.switch)
                .font(.system(size: 11))
        }
    }

    private func sourceRow(_ source: AppUpdateSource) -> some View {
        HStack(spacing: 7) {
            Image(systemName: source.kind == .gitHub ? "chevron.left.forwardslash.chevron.right" : "shippingbox")
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(source.kind == .gitHub ? .orange : .secondary)
                .frame(width: 14)
            VStack(alignment: .leading, spacing: 1) {
                Text(source.name)
                    .font(.system(size: 10, weight: .medium))
                    .lineLimit(1)
                Text(source.subtitle)
                    .font(.system(size: 8.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 2)
            Button(role: .destructive) {
                updates.removeSource(source)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("移除来源")
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.primary.opacity(0.04)))
    }

    private var mainPane: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("应用更新")
                        .font(.system(size: 18, weight: .semibold))
                    Text(appModel.selectedDevice.map { "\($0.name) · \($0.udid)" } ?? "未选择设备")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Text("\(updates.installedApps.count) 应用")
                    .font(.system(size: 10))
                    .foregroundStyle(UCPalette.faint)
                Text("\(updateCount) 可更新")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(updateCount > 0 ? UCPalette.amber : UCPalette.dim)
                Button {
                    selectedUpdateIDs = Set(updates.updates.map(\.id))
                    updates.upgrade(updates.updates, installAfter: true)
                } label: {
                    Text("全部更新")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7).fill(UCPalette.amber.opacity(0.18)))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(UCPalette.amber.opacity(0.45), lineWidth: 1))
                        .foregroundStyle(UCPalette.amber)
                }
                .buttonStyle(.plain)
                .disabled(updates.isBatchUpdating || updateCount == 0 || !installable)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField("搜索 App、Bundle ID", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11))
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.05)))
            .padding(.horizontal, 14)
            .padding(.vertical, 9)

            Divider()

            if updates.isScanning {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("正在读取设备 App 并检查更新…")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if updates.installedApps.isEmpty {
                emptyState
            } else if filteredApps.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 22, weight: .light))
                        .foregroundStyle(.tertiary)
                    Text("没有匹配的 App")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        if let message = updates.message {
                            Text(message)
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14)
                        }
                        if updates.sources.isEmpty {
                            Text("已读取 \(updates.installedApps.count) 个 App。添加来源后可检查更新；当前只显示已安装 App。")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14)
                        }
                        ForEach(filteredApps) { app in
                            let update = updateMap[app.bundleID]
                            InstalledAppUpdateRow(
                                app: app,
                                update: update,
                                updates: updates,
                                appModel: appModel,
                                selected: Binding(
                                    get: { update.map { selectedUpdateIDs.contains($0.id) } ?? false },
                                    set: { isOn in
                                        guard let update else { return }
                                        if isOn { selectedUpdateIDs.insert(update.id) }
                                        else { selectedUpdateIDs.remove(update.id) }
                                    })
                            )
                        }
                    }
                    .padding(12)
                }
            }

            if let error = updates.downloadError {
                Text(error)
                    .font(.system(size: 10))
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)
            }

            Divider()
            scanLogPanel
            Divider()
            footer
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var scanLogPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "terminal")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("日志")
                    .font(.system(size: 10, weight: .semibold))
                Text("\(updates.scanLog.count) 行")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                Spacer()
                Button("清空") { updates.clearScanLog() }
                    .buttonStyle(.borderless)
                    .font(.system(size: 9))
                    .disabled(updates.scanLog.isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(updates.scanLog.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(size: 9.5, design: .monospaced))
                                .foregroundStyle(line.contains("失败") ? Color.red.opacity(0.85) : Color.secondary)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)
                }
                .onChange(of: updates.scanLog.count) { _, _ in
                    guard let last = updates.scanLog.indices.last else { return }
                    withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(last, anchor: .bottom) }
                }
            }
        }
        .frame(height: 92)
        .background(Color.black.opacity(0.18))
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "shippingbox")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(.tertiary)
            Text(updates.message ?? "扫描设备后，这里会列出已安装的 App。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if updates.sources.isEmpty {
                Text("第 1 步：添加 AltStore 源或 GitHub 仓库\n第 2 步：扫描设备")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(30)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if updates.isBatchUpdating {
                ProgressView().controlSize(.small)
                Text(updates.batchStatus)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Button("取消") { updates.cancelBatch() }
                    .buttonStyle(.borderless)
            } else {
                Button(allSelected ? "取消全选" : "全选") {
                    if allSelected { selectedUpdateIDs.removeAll() }
                    else { selectedUpdateIDs = Set(updates.updates.map(\.id)) }
                }
                .buttonStyle(.borderless)
                .disabled(updates.updates.isEmpty)
                Text("已选 \(selectedUpdateIDs.count) / \(updates.updates.count)")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("关闭") { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button {
                showAddSource = true
            } label: {
                Label("添加来源", systemImage: "plus")
            }
            Button {
                Task { await updates.scan(deviceID: appModel.selectedDevice?.udid) }
            } label: {
                Label("扫描设备", systemImage: "magnifyingglass")
            }
            .disabled(updates.isScanning || appModel.selectedDevice == nil)
            Button(updates.isBatchUpdating ? "取消升级" : "升级选中 (\(selectedUpdateIDs.count))") {
                if updates.isBatchUpdating { updates.cancelBatch() }
                else { updates.upgrade(selectedUpdates, installAfter: true) }
            }
            .buttonStyle(.borderedProminent)
            .disabled(!updates.isBatchUpdating && (selectedUpdates.isEmpty || !installable))
            .help(installable ? "依次下载并安装选中的更新" : "需要已连接设备与有效证书")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }
}

private struct InstalledAppUpdateRow: View {
    let app: InstalledApp
    let update: AppUpdate?
    @ObservedObject var updates: UpdateCenterModel
    @ObservedObject var appModel: AppModel
    @Binding var selected: Bool
    @State private var showGitHubSearch = false

    private var downloading: Bool { update.map { updates.downloadingUpdateID == $0.id } ?? false }
    private var installable: Bool {
        appModel.selectedDevice?.connected == true && appModel.selectedCertificate != nil
    }
    private var tint: Color { update == nil ? .secondary : .orange }

    private var badge: String {
        if update != nil { return "可更新" }
        return updates.sources.isEmpty ? "未配置" : "已最新"
    }

    var body: some View {
        HStack(spacing: 12) {
            Button {
                selected.toggle()
            } label: {
                Image(systemName: update == nil ? "minus" : (selected ? "checkmark.square.fill" : "square"))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(update == nil ? Color.secondary.opacity(0.35) : (selected ? Color.accentColor : Color.secondary))
            }
            .buttonStyle(.borderless)
            .disabled(update == nil || updates.isBatchUpdating)
            .frame(width: 16)

            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(LinearGradient(colors: [tint.opacity(0.30), tint.opacity(0.12)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 30, height: 30)
                Text(String(app.name.prefix(1)))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(app.name)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                Text(app.bundleID)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 1) {
                if let update {
                    Text("\(app.version) → \(update.latestVersion)")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.orange)
                } else {
                    Text(app.version)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Text(update?.sourceName ?? "未配置来源")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 180, alignment: .trailing)

            Text(badge)
                .font(.system(size: 10, weight: .medium))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(RoundedRectangle(cornerRadius: 5).fill(tint.opacity(0.16)))
                .foregroundStyle(tint)
                .frame(width: 66)

            if downloading {
                VStack(spacing: 2) {
                    ProgressView(value: updates.downloadProgress)
                        .frame(width: 66)
                    Text("\(Int(updates.downloadProgress * 100))%")
                        .font(.system(size: 8, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                .frame(width: 66)
            } else if let update {
                Button("更新") {
                    updates.download(update, installAfter: true)
                }
                .font(.system(size: 10.5, weight: .semibold))
                .frame(width: 66)
                .disabled(!installable || update.downloadURL == nil || updates.isBatchUpdating)
                .help(installable ? "下载并安装此更新" : "需要已连接设备与有效证书")
            } else {
                Button("搜索") { showGitHubSearch = true }
                    .font(.system(size: 10.5, weight: .semibold))
                    .frame(width: 66)
                    .disabled(updates.isBatchUpdating)
                    .help("在 GitHub 搜索此 App 的 IPA")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(update == nil ? Color.primary.opacity(0.035) : Color.orange.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(update == nil ? Color.primary.opacity(0.08) : Color.orange.opacity(0.22), lineWidth: 1)
        )
        .sheet(isPresented: $showGitHubSearch) {
            GitHubMatchSheet(app: app, updates: updates, appModel: appModel)
        }
    }
}

private struct UpdateRow: View {
    let update: AppUpdate
    @ObservedObject var updates: UpdateCenterModel
    @ObservedObject var appModel: AppModel
    @Binding var selected: Bool

    private var downloading: Bool { updates.downloadingUpdateID == update.id }
    private var installable: Bool {
        appModel.selectedDevice?.connected == true && appModel.selectedCertificate != nil
    }

    private var updateMap: [String: AppUpdate] {
        Dictionary(uniqueKeysWithValues: updates.updates.map { ($0.app.bundleID, $0) })
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Button {
                selected.toggle()
            } label: {
                Image(systemName: selected ? "checkmark.square.fill" : "square")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
            }
            .buttonStyle(.borderless)
            .disabled(updates.isBatchUpdating)
            RoundedRectangle(cornerRadius: 7)
                .fill(Color.orange.opacity(0.16))
                .frame(width: 36, height: 36)
                .overlay(Text(String(update.app.name.prefix(1))).font(.system(size: 15, weight: .bold)))
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(update.app.name).font(.system(size: 13, weight: .semibold))
                    Text(update.sourceKind == .gitHub ? "GitHub" : "三方源")
                        .font(.system(size: 8.5, weight: .medium))
                        .padding(.horizontal, 5).padding(.vertical, 2)
                        .background(Color.secondary.opacity(0.12), in: Capsule())
                }
                Text(update.app.bundleID)
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Text(update.app.version).foregroundStyle(.secondary)
                    Image(systemName: "arrow.right").font(.system(size: 8)).foregroundStyle(.tertiary)
                    Text(update.latestVersion).foregroundStyle(.green)
                    if let size = update.sizeLabel { Text("· \(size)").foregroundStyle(.secondary) }
                }
                .font(.system(size: 10.5))
                if let notes = update.notes, !notes.isEmpty {
                    Text(notes).font(.system(size: 9.5)).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            if downloading {
                VStack(alignment: .trailing, spacing: 4) {
                    ProgressView(value: updates.downloadProgress)
                        .frame(width: 110)
                    HStack(spacing: 6) {
                        Text("\(Int(updates.downloadProgress * 100))%")
                            .font(.system(size: 9, design: .monospaced))
                        Button("取消") { updates.cancelDownload() }
                            .font(.system(size: 9))
                            .buttonStyle(.borderless)
                    }
                }
            } else {
                VStack(alignment: .trailing, spacing: 5) {
                    Button("下载并安装") { updates.download(update, installAfter: true) }
                        .disabled(!installable || update.downloadURL == nil)
                        .help(installable ? "下载后加入清单并安装" : "需要已连接设备与有效证书")
                    Button("仅下载") { updates.download(update, installAfter: false) }
                        .buttonStyle(.borderless)
                        .font(.system(size: 10))
                        .disabled(update.downloadURL == nil)
                }
            }
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9))
    }
}

private struct GitHubMatchSheet: View {
    let app: InstalledApp
    @ObservedObject var updates: UpdateCenterModel
    @ObservedObject var appModel: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var query: String
    @State private var results: [GitHubRepoHit] = []
    @State private var page = 1
    @State private var isSearching = false
    @State private var searched = false
    @State private var error: String?
    @State private var isLoadingMore = false

    init(app: InstalledApp, updates: UpdateCenterModel, appModel: AppModel) {
        self.app = app
        self.updates = updates
        self.appModel = appModel
        _query = State(initialValue: app.name)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "chevron.left.forwardslash.chevron.right")
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 1) {
                    Text("GitHub 搜索").font(.system(size: 17, weight: .semibold))
                    Text(app.name + " · " + app.bundleID)
                        .font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
            }
            .padding(16)

            HStack(spacing: 8) {
                TextField("搜索 GitHub 仓库", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { Task { await search(page: 1) } }
                Button("搜索") { Task { await search(page: 1) } }
                    .disabled(isSearching)
                Button("手动添加") { dismiss() }
                    .buttonStyle(.borderless)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            if isSearching {
                ProgressView("正在搜索 GitHub…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                    Text(error).font(.system(size: 11)).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(30)
            } else if results.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(.secondary)
                    Text(searched ? "没有找到匹配的仓库" : "输入关键词搜索 GitHub 仓库")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                    Text("找不到时可直接关闭，使用「添加来源」手动填写 owner/repo")
                        .font(.system(size: 9.5)).foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 7) {
                        ForEach(results) { hit in
                            HStack(alignment: .top, spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 5) {
                                        Text(hit.fullName).font(.system(size: 12, weight: .semibold))
                                        if isRecommended(hit) {
                                            Text("推荐")
                                                .font(.system(size: 8, weight: .medium))
                                                .padding(.horizontal, 5).padding(.vertical, 2)
                                                .background(Color.green.opacity(0.15), in: Capsule())
                                                .foregroundStyle(.green)
                                        }
                                    }
                                    if let desc = hit.description, !desc.isEmpty {
                                        Text(desc).font(.system(size: 9.5)).foregroundStyle(.secondary).lineLimit(2)
                                    }
                                    HStack(spacing: 8) {
                                        Label("\(hit.stars)", systemImage: "star")
                                        Text(hit.updatedAt.prefix(10))
                                    }
                                    .font(.system(size: 9)).foregroundStyle(.tertiary)
                                }
                                Spacer()
                                Button("使用") {
                                    use(hit)
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.small)
                            }
                            .padding(10)
                            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                    .padding(14)
                }
                HStack(spacing: 10) {
                    Button("上一页") { Task { await search(page: max(1, page - 1)) } }
                        .disabled(page <= 1 || isSearching)
                    Text("第 \(page) 页").font(.system(size: 10)).foregroundStyle(.secondary)
                    Button("下一页") { Task { await search(page: page + 1) } }
                        .disabled(results.count < 10 || isSearching)
                    Spacer()
                    Text("找不到？关闭后手动添加")
                        .font(.system(size: 9)).foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
            }
        }
        .frame(width: 760, height: 600)
        .task { await search(page: 1) }
    }

    private func isRecommended(_ hit: GitHubRepoHit) -> Bool {
        let n = app.name.lowercased()
        return hit.fullName.lowercased().contains(n) || (hit.description ?? "").lowercased().contains(n)
    }

    private func use(_ hit: GitHubRepoHit) {
        updates.addGitHubSource(repo: hit.fullName, bundleID: app.bundleID, appName: app.name)
        if let deviceID = appModel.selectedDevice?.udid {
            Task { await updates.scan(deviceID: deviceID) }
        }
        dismiss()
    }

    private func search(page newPage: Int) async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        isSearching = true
        error = nil
        defer { isSearching = false }
        do {
            results = try await updates.searchGitHub(query: q, page: newPage)
            page = newPage
            searched = true
        } catch {
            self.error = "搜索失败：" + error.localizedDescription
        }
    }
}

private struct AddUpdateSourceView: View {
    @ObservedObject var updates: UpdateCenterModel
    @ObservedObject var appModel: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var kind = AppUpdateSource.Kind.altStore
    @State private var url = ""
    @State private var repo = ""
    @State private var bundleID = ""
    @State private var appName = ""
    @State private var isAdding = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("添加更新源").font(.system(size: 18, weight: .semibold))
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
            }
            Picker("来源类型", selection: $kind) {
                Text("三方源（AltStore JSON）").tag(AppUpdateSource.Kind.altStore)
                Text("GitHub 仓库").tag(AppUpdateSource.Kind.gitHub)
            }
            .pickerStyle(.segmented)

            if kind == .altStore {
                Text("粘贴 AltStore 兼容的 source.json 地址。")
                    .font(.system(size: 10.5)).foregroundStyle(.secondary)
                TextField("https://example.com/apps.json", text: $url)
                    .textFieldStyle(.roundedBorder)
            } else {
                Text("GitHub Releases 中需要有 .ipa 资产；选择它对应的已安装 App。")
                    .font(.system(size: 10.5)).foregroundStyle(.secondary)
                TextField("owner/repo", text: $repo)
                    .textFieldStyle(.roundedBorder)
                if updates.installedApps.isEmpty {
                    TextField("Bundle ID（可先扫描设备）", text: $bundleID)
                        .textFieldStyle(.roundedBorder)
                } else {
                    Picker("关联 App", selection: $bundleID) {
                        Text("请选择").tag("")
                        ForEach(updates.installedApps) { app in
                            Text("\(app.name) · \(app.bundleID)").tag(app.bundleID)
                        }
                    }
                    .onChange(of: bundleID) { _, value in
                        appName = updates.installedApps.first(where: { $0.bundleID == value })?.name ?? ""
                    }
                }
            }

            if let message = updates.message {
                Text(message).font(.system(size: 10)).foregroundStyle(.secondary)
            }
            Spacer()
            HStack {
                Spacer()
                Button("取消") { dismiss() }
                Button(isAdding ? "添加中…" : "添加") { add() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(isAdding || (kind == .altStore ? url.isEmpty : (repo.isEmpty || bundleID.isEmpty)))
            }
        }
        .padding(20)
        .frame(width: 520, height: 340)
    }

    private func add() {
        if kind == .altStore {
            isAdding = true
            Task {
                await updates.addAltStoreSource(url)
                isAdding = false
                if updates.message?.hasPrefix("已添加") == true { dismiss() }
            }
        } else {
            updates.addGitHubSource(repo: repo, bundleID: bundleID, appName: appName)
            dismiss()
        }
    }
}
