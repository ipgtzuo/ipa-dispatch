import SwiftUI

struct UpdateCenterView: View {
    @ObservedObject var updates: UpdateCenterModel
    @ObservedObject var appModel: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var showAddSource = false
    @State private var selectedUpdateIDs: Set<UUID> = []
    @State private var query = ""
    @State private var confirmAll = false
    @State private var onlyUpdates = false
    @State private var didAutoScan = false
    @State private var logExpanded = false

    private var p: Palette { Palette(scheme: scheme) }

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
        .background(p.paper)
        .task {
            guard !didAutoScan else { return }
            didAutoScan = true
            try? await Task.sleep(nanoseconds: 350_000_000)
            let id = appModel.selectedDevice?.udid
                ?? appModel.devices.first(where: { $0.connected })?.udid
                ?? appModel.devices.first?.udid
            guard let id else {
                updates.appendScanLog(appModel.t("updateCenter.autoScan.noDevice"))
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
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [p.statusInfo, p.statusNeutral],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 34, height: 34)
                Image(systemName: "square.stack.3d.up.forward.fill")
                    .font(.body(16, weight: .semibold))
                    .foregroundStyle(.black.opacity(0.82))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(appModel.t("updateCenter.title"))
                    .font(.display(19))
                    .foregroundStyle(p.ink)
                Text(appModel.t("updateCenter.subtitle"))
                    .font(.body(10.5))
                    .foregroundStyle(p.inkSoft)
            }
            Spacer()
            Text("v1.0")
                .font(.mono(10.5))
                .foregroundStyle(p.inkFaint)
        }
        .padding(.horizontal, 20)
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
                VStack(alignment: .leading, spacing: 20) {
                    deviceSection
                    sourceSection
                    optionsSection
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
            }
            Spacer(minLength: 8)
            VStack(spacing: 8) {
                Button {
                    Task { await updates.scan(deviceID: appModel.selectedDevice?.udid) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: updates.isScanning ? "stop.fill" : "arrow.triangle.2.circlepath")
                            .font(.body(11, weight: .bold))
                        Text(updates.isScanning ? appModel.t("updateCenter.scan.buttonScanning") : appModel.t("updateCenter.scan.action"))
                            .font(.body(12.5, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(RoundedRectangle(cornerRadius: 14).fill(p.verified.opacity(0.22)))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(p.verified.opacity(0.55), lineWidth: 1))
                    .foregroundStyle(p.verified)
                }
                .buttonStyle(.plain)
                .disabled(updates.isScanning || appModel.selectedDevice == nil)
                HStack(spacing: 6) {
                    Circle().fill(updates.isScanning ? p.statusWarning : p.verified)
                        .frame(width: 5, height: 5)
                    Text(updates.isScanning ? appModel.t("updateCenter.scan.statusScanning") : appModel.t("updateCenter.count.installedApps", String(updates.installedApps.count)))
                        .font(.body(9.5))
                        .foregroundStyle(p.inkFaint)
                    Spacer()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .frame(width: 292)
        .background(p.card)
    }

    private var deviceSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(appModel.t("updateCenter.section.device"), systemImage: "iphone.gen3")
                .font(.body(11, weight: .medium))
                .foregroundStyle(p.inkSoft)
            if appModel.devices.isEmpty {
                Text(appModel.t("updateCenter.device.none"))
                    .font(.body(11))
                    .foregroundStyle(p.inkFaint)
            } else {
                ForEach(appModel.devices) { device in
                    Button {
                        appModel.selectDevice(device.udid)
                    } label: {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(device.connected ? p.verified : p.inkFaint)
                                .frame(width: 6, height: 6)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(device.name)
                                    .font(.body(11.5, weight: .medium))
                                    .foregroundStyle(appModel.selectedDeviceID == device.udid ? .primary : .secondary)
                                    .lineLimit(1)
                                Text(device.connected ? appModel.deviceConnectionText(device) : appModel.t("updateCenter.device.disconnected"))
                                    .font(.body(9.5))
                                    .foregroundStyle(p.inkFaint)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(appModel.selectedDeviceID == device.udid ? p.signalSoft : Color.clear)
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
                Label(appModel.t("updateCenter.section.sources"), systemImage: "link")
                    .font(.body(11, weight: .medium))
                    .foregroundStyle(p.inkSoft)
                Spacer()
                Button { showAddSource = true } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus").font(.body(9.5, weight: .bold))
                        Text(appModel.t("updateCenter.add")).font(.body(10.5, weight: .medium))
                    }
                    .foregroundStyle(.orange)
                }
                .buttonStyle(.plain)
            }
            Text(appModel.t("updateCenter.count.sources", String(updates.sources.count)))
                .font(.body(10.5))
                .foregroundStyle(p.inkFaint)
            if updates.sources.isEmpty {
                Text(appModel.t("updateCenter.sources.empty"))
                    .font(.body(10.5))
                    .foregroundStyle(p.inkFaint)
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
            Label(appModel.t("updateCenter.section.options"), systemImage: "slider.horizontal.3")
                .font(.body(11, weight: .medium))
                .foregroundStyle(p.inkSoft)
            Toggle(appModel.t("updateCenter.options.onlyUpdates"), isOn: $onlyUpdates)
                .toggleStyle(.switch)
                .font(.body(11))
        }
    }

    private func sourceRow(_ source: AppUpdateSource) -> some View {
        HStack(spacing: 8) {
            Image(systemName: source.kind == .gitHub ? "chevron.left.forwardslash.chevron.right" : "shippingbox")
                .font(.body(9.5, weight: .medium))
                .foregroundStyle(source.kind == .gitHub ? .orange : .secondary)
                .frame(width: 14)
            VStack(alignment: .leading, spacing: 1) {
                Text(source.name)
                    .font(.body(10.5, weight: .medium))
                    .lineLimit(1)
                Text(source.subtitle)
                    .font(.body(8.5))
                    .foregroundStyle(p.inkSoft)
                    .lineLimit(1)
            }
            Spacer(minLength: 2)
            Button(role: .destructive) {
                updates.removeSource(source)
            } label: {
                Image(systemName: "trash")
                    .font(.body(8.5, weight: .semibold))
                    .foregroundStyle(p.inkSoft)
            }
            .buttonStyle(.plain)
            .help(appModel.t("updateCenter.source.remove"))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.paperRaised))
    }

    private var mainPane: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(appModel.t("updateCenter.section.apply"))
                        .font(.display(22))
                    Text(appModel.selectedDevice.map { "\($0.name) · \($0.udid)" } ?? appModel.t("updateCenter.device.noneSelected"))
                        .font(.body(10.5))
                        .foregroundStyle(p.inkSoft)
                        .lineLimit(1)
                }
                Spacer()
                Text(appModel.t("updateCenter.count.apps", String(updates.installedApps.count)))
                    .font(.body(10.5))
                    .foregroundStyle(p.inkFaint)
                Text(appModel.t("updateCenter.count.updates", String(updateCount)))
                    .font(.body(10.5, weight: .medium))
                    .foregroundStyle(updateCount > 0 ? p.statusWarning : p.inkSoft)
                Button {
                    confirmAll = true
                } label: {
                    Text("\(appModel.t("updateCenter.updateAll")) (\(updateCount))")
                        .font(.body(11, weight: .semibold))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 11).fill(p.statusWarning.opacity(0.16)))
                        .overlay(RoundedRectangle(cornerRadius: 11).stroke(p.statusWarning.opacity(0.55), lineWidth: 1))
                        .foregroundStyle(p.statusWarning)
                }
                .buttonStyle(.plain)
                .disabled(updates.isBatchUpdating || updateCount == 0 || !installable)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .sheet(isPresented: $confirmAll) {
                UpdateAllConfirmSheet(
                    count: updateCount,
                    lines: updates.updates.map { "\($0.app.name)  \($0.versionLine)" },
                    onCancel: { confirmAll = false },
                    onConfirm: {
                        confirmAll = false
                        selectedUpdateIDs = Set(updates.updates.map(\.id))
                        updates.upgrade(updates.updates, installAfter: true)
                    },
                    t: { appModel.t($0) }
                )
            }

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.body(10.5, weight: .medium))
                    .foregroundStyle(p.inkSoft)
                TextField(appModel.t("updateCenter.search.placeholder"), text: $query)
                    .textFieldStyle(.plain)
                    .font(.body(11))
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.body(10.5))
                            .foregroundStyle(p.inkFaint)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(p.paperDeep))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            if updates.isScanning {
                VStack(spacing: 10) {
                    ProgressView()
                    Text(appModel.t("updateCenter.loading.apps"))
                        .font(.body(11))
                        .foregroundStyle(p.inkSoft)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if updates.installedApps.isEmpty {
                emptyState
            } else if filteredApps.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.body(22, weight: .light))
                        .foregroundStyle(p.inkFaint)
                    Text(appModel.t("updateCenter.apps.noMatch"))
                        .font(.body(11))
                        .foregroundStyle(p.inkSoft)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 6) {
                        if let message = updates.message {
                            Text(message)
                                .font(.body(10.5))
                                .foregroundStyle(p.inkSoft)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14)
                        }
                        if updates.sources.isEmpty {
                            Text(appModel.t("updateCenter.status.scanHint", String(updates.installedApps.count)))
                                .font(.body(10.5))
                                .foregroundStyle(p.inkSoft)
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
                    .font(.body(10.5))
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
                    .font(.body(9.5, weight: .semibold))
                    .foregroundStyle(p.inkSoft)
                Text(appModel.t("updateCenter.section.log"))
                    .font(.body(10.5, weight: .semibold))
                Text(appModel.t("updateCenter.count.logLines", String(updates.scanLog.count)))
                    .font(.body(9.5))
                    .foregroundStyle(p.inkFaint)
                Spacer()
                Button(appModel.t("updateCenter.log.clear")) { updates.clearScanLog() }
                    .buttonStyle(.borderless)
                    .font(.body(9.5))
                    .disabled(updates.scanLog.isEmpty)
                Button {
                    withAnimation(.easeOut(duration: 0.16)) { logExpanded.toggle() }
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.body(9.5, weight: .semibold))
                        .rotationEffect(.degrees(logExpanded ? 0 : -90))
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .help(appModel.t("updateCenter.log.toggle"))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            if logExpanded {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(updates.scanLog.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.mono(9.5))
                                .foregroundStyle(line.contains(appModel.t("updateCenter.log.failedMarker")) ? p.consoleTextDanger : p.consoleText)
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
            .frame(height: 68)
            }
        }
        .frame(height: logExpanded ? 92 : 26)
        .background(p.console)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "shippingbox")
                .font(.body(28, weight: .light))
                .foregroundStyle(p.inkFaint)
            Text(updates.message ?? appModel.t("updateCenter.apps.empty"))
                .font(.body(12.5))
                .foregroundStyle(p.inkSoft)
                .multilineTextAlignment(.center)
            if updates.sources.isEmpty {
                Text(appModel.t("updateCenter.guide.steps"))
                    .font(.body(10.5))
                    .foregroundStyle(p.inkFaint)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }

    private var footer: some View {
        HStack(spacing: 10) {
            if updates.isBatchUpdating {
                ProgressView().controlSize(.small)
                Text(updates.batchStatus)
                    .font(.body(10.5))
                    .foregroundStyle(p.inkSoft)
                    .lineLimit(1)
                Button(appModel.t("updateCenter.cancel")) { updates.cancelBatch() }
                    .buttonStyle(.borderless)
            } else {
                Button(allSelected ? appModel.t("updateCenter.select.none") : appModel.t("updateCenter.select.all")) {
                    if allSelected { selectedUpdateIDs.removeAll() }
                    else { selectedUpdateIDs = Set(updates.updates.map(\.id)) }
                }
                .buttonStyle(.borderless)
                .disabled(updates.updates.isEmpty)
                Text(appModel.t("updateCenter.count.selected", String(selectedUpdateIDs.count), String(updates.updates.count)))
                    .font(.body(10.5))
                    .foregroundStyle(p.inkSoft)
            }

            Spacer()

            Button(appModel.t("updateCenter.close")) { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button {
                showAddSource = true
            } label: {
                Label(appModel.t("updateCenter.source.add"), systemImage: "plus")
            }
            Button {
                Task { await updates.scan(deviceID: appModel.selectedDevice?.udid) }
            } label: {
                Label(appModel.t("updateCenter.scan"), systemImage: "magnifyingglass")
            }
            .disabled(updates.isScanning || appModel.selectedDevice == nil)
            Button(updates.isBatchUpdating ? appModel.t("updateCenter.batch.cancel") : appModel.t("updateCenter.batch.updateSelected", String(selectedUpdateIDs.count))) {
                if updates.isBatchUpdating { updates.cancelBatch() }
                else { updates.upgrade(selectedUpdates, installAfter: true) }
            }
            .buttonStyle(.borderedProminent)
            .tint(p.accentSolid)      // accent.solid：系统强调色是第二套橙的来源，这里收口
            .disabled(!updates.isBatchUpdating && (selectedUpdates.isEmpty || !installable))
            .help(installable ? appModel.t("updateCenter.batch.help") : appModel.t("updateCenter.needsDeviceAndCert"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

private struct InstalledAppUpdateRow: View {
    let app: InstalledApp
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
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
        if update != nil { return appModel.t("updateCenter.status.available") }
        return updates.sources.isEmpty ? appModel.t("updateCenter.status.unconfigured") : appModel.t("updateCenter.status.upToDate")
    }

    var body: some View {
        HStack(spacing: 12) {
            Button {
                selected.toggle()
            } label: {
                Image(systemName: update == nil ? "minus" : (selected ? "checkmark.square.fill" : "square"))
                    .font(.body(13, weight: .medium))
                    .foregroundStyle(update == nil ? p.inkFaint : (selected ? p.signal : p.inkSoft))
            }
            .buttonStyle(.borderless)
            .disabled(update == nil || updates.isBatchUpdating)
            .frame(width: 16)

            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [tint.opacity(0.35), tint.opacity(0.10)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 30, height: 30)
                Text(String(app.name.prefix(1)))
                    .font(.body(13, weight: .semibold))
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(app.name)
                    .font(.body(12.5, weight: .medium))
                    .lineLimit(1)
                Text(app.bundleID)
                    .font(.mono(10.5))
                    .foregroundStyle(p.inkSoft)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 1) {
                if let update {
                    Text("\(app.version) → \(update.latestVersion)")
                        .font(.mono(10.5))
                        .foregroundStyle(.orange)
                } else {
                    Text(app.version)
                        .font(.mono(10.5))
                        .foregroundStyle(p.inkSoft)
                }
                Text(update?.sourceName ?? appModel.t("updateCenter.source.none"))
                    .font(.body(9.5))
                    .foregroundStyle(p.inkSoft)
                    .lineLimit(1)
            }
            .frame(width: 180, alignment: .trailing)

            Text(badge)
                .font(.body(10.5, weight: .medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 11).fill(tint.opacity(0.16)))
                .foregroundStyle(tint)
                .frame(width: 66)

            if downloading {
                VStack(spacing: 2) {
                    ProgressView(value: updates.downloadProgress)
                        .frame(width: 66)
                    Text("\(Int(updates.downloadProgress * 100))%")
                        .font(.mono(8.5))
                        .foregroundStyle(p.inkSoft)
                }
                .frame(width: 66)
            } else if let update {
                Button(appModel.t("updateCenter.update")) {
                    updates.download(update, installAfter: true)
                }
                .font(.body(10.5, weight: .semibold))
                .frame(width: 66)
                .disabled(!installable || update.downloadURL == nil || updates.isBatchUpdating)
                .help(installable ? appModel.t("updateCenter.update.help") : appModel.t("updateCenter.needsDeviceAndCert"))
            } else {
                Button(appModel.t("updateCenter.search")) { showGitHubSearch = true }
                    .font(.body(10.5, weight: .semibold))
                    .frame(width: 66)
                    .disabled(updates.isBatchUpdating)
                    .help(appModel.t("updateCenter.search.githubHelp"))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(update == nil ? p.paperRaised : p.statusWarningSoft)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(update == nil ? p.line : p.statusWarning.opacity(0.55), lineWidth: 1)
        )
        .sheet(isPresented: $showGitHubSearch) {
            GitHubMatchSheet(app: app, updates: updates, appModel: appModel)
        }
    }
}

private struct UpdateRow: View {
    let update: AppUpdate
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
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
                    .font(.body(13, weight: .medium))
                    .foregroundStyle(selected ? p.signal : p.inkSoft)
            }
            .buttonStyle(.borderless)
            .disabled(updates.isBatchUpdating)
            RoundedRectangle(cornerRadius: 11)
                .fill(p.statusWarningSoft)
                .frame(width: 36, height: 36)
                .overlay(Text(String(update.app.name.prefix(1))).font(.body(14, weight: .bold)))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(update.app.name).font(.body(13, weight: .semibold))
                    Text(update.sourceKind == .gitHub ? "GitHub" : appModel.t("updateCenter.source.thirdParty"))
                        .font(.body(8.5, weight: .medium))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(p.paperDeep, in: Capsule())
                }
                Text(update.app.bundleID)
                    .font(.mono(9.5))
                    .foregroundStyle(p.inkSoft)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(update.app.version).foregroundStyle(p.inkSoft)
                    Image(systemName: "arrow.right").font(.body(8.5)).foregroundStyle(p.inkFaint)
                    Text(update.latestVersion).foregroundStyle(p.verified)
                    if let size = update.sizeLabel { Text("· \(size)").foregroundStyle(p.inkSoft) }
                }
                .font(.body(10.5))
                if let notes = update.notes, !notes.isEmpty {
                    Text(notes).font(.body(9.5)).foregroundStyle(p.inkSoft).lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            if downloading {
                VStack(alignment: .trailing, spacing: 4) {
                    ProgressView(value: updates.downloadProgress)
                        .frame(width: 110)
                    HStack(spacing: 6) {
                        Text("\(Int(updates.downloadProgress * 100))%")
                            .font(.mono(9.5))
                        Button(appModel.t("updateCenter.cancel")) { updates.cancelDownload() }
                            .font(.body(9.5))
                            .buttonStyle(.borderless)
                    }
                }
            } else {
                VStack(alignment: .trailing, spacing: 6) {
                    Button(appModel.t("updateCenter.download.install")) { updates.download(update, installAfter: true) }
                        .disabled(!installable || update.downloadURL == nil)
                        .help(installable ? appModel.t("updateCenter.download.installHelp") : appModel.t("updateCenter.needsDeviceAndCert"))
                    Button(appModel.t("updateCenter.download.only")) { updates.download(update, installAfter: false) }
                        .buttonStyle(.borderless)
                        .font(.body(10.5))
                        .disabled(update.downloadURL == nil)
                }
            }
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct GitHubMatchSheet: View {
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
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
                    Text(appModel.t("updateCenter.github.title")).font(.display(22))
                    Text(app.name + " · " + app.bundleID)
                        .font(.body(10.5)).foregroundStyle(p.inkSoft).lineLimit(1)
                }
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
            }
            .padding(16)

            HStack(spacing: 8) {
                TextField(appModel.t("updateCenter.github.placeholder"), text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { Task { await search(page: 1) } }
                Button(appModel.t("updateCenter.search")) { Task { await search(page: 1) } }
                    .disabled(isSearching)
                Button(appModel.t("updateCenter.source.manual")) { dismiss() }
                    .buttonStyle(.borderless)
                    .font(.body(10.5))
                    .foregroundStyle(p.inkSoft)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            if isSearching {
                ProgressView(appModel.t("updateCenter.github.searching"))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let error {
                VStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                    Text(error).font(.body(11)).foregroundStyle(p.inkSoft)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(32)
            } else if results.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.body(22, weight: .light))
                        .foregroundStyle(p.inkSoft)
                    Text(searched ? appModel.t("updateCenter.github.noResults") : appModel.t("updateCenter.github.hint"))
                        .font(.body(11)).foregroundStyle(p.inkSoft)
                    Text(appModel.t("updateCenter.github.hintManual"))
                        .font(.body(9.5)).foregroundStyle(p.inkFaint)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(results) { hit in
                            HStack(alignment: .top, spacing: 10) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text(hit.fullName).font(.body(12.5, weight: .semibold))
                                        if isRecommended(hit) {
                                            Text(appModel.t("updateCenter.github.recommended"))
                                                .font(.body(8.5, weight: .medium))
                                                .padding(.horizontal, 6).padding(.vertical, 2)
                                                .background(p.verifiedSoft, in: Capsule())
                                                .foregroundStyle(p.verified)
                                        }
                                    }
                                    if let desc = hit.description, !desc.isEmpty {
                                        Text(desc).font(.body(9.5)).foregroundStyle(p.inkSoft).lineLimit(2)
                                    }
                                    HStack(spacing: 8) {
                                        Label("\(hit.stars)", systemImage: "star")
                                        Text(hit.updatedAt.prefix(10))
                                    }
                                    .font(.body(9.5)).foregroundStyle(p.inkFaint)
                                }
                                Spacer()
                                Button(appModel.t("updateCenter.github.use")) {
                                    use(hit)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(p.accentSolid)   // accent.solid
                                .controlSize(.small)
                            }
                            .padding(10)
                            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
                        }
                    }
                    .padding(14)
                }
                HStack(spacing: 10) {
                    Button(appModel.t("updateCenter.page.prev")) { Task { await search(page: max(1, page - 1)) } }
                        .disabled(page <= 1 || isSearching)
                    Text(appModel.t("updateCenter.github.page", String(page))).font(.body(10.5)).foregroundStyle(p.inkSoft)
                    Button(appModel.t("updateCenter.page.next")) { Task { await search(page: page + 1) } }
                        .disabled(results.count < 10 || isSearching)
                    Spacer()
                    Text(appModel.t("updateCenter.github.closeHint"))
                        .font(.body(9.5)).foregroundStyle(p.inkFaint)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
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
            self.error = appModel.t("updateCenter.github.searchFailed") + error.localizedDescription
        }
    }
}

private struct AddUpdateSourceView: View {
    @ObservedObject var updates: UpdateCenterModel
    @ObservedObject var appModel: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    @State private var kind = AppUpdateSource.Kind.altStore
    @State private var url = ""
    @State private var repo = ""
    @State private var bundleID = ""
    @State private var appName = ""
    @State private var isAdding = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(appModel.t("updateCenter.source.addTitle")).font(.display(22))
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark") }
                    .buttonStyle(.borderless)
            }
            Picker(appModel.t("updateCenter.source.kind"), selection: $kind) {
                Text(appModel.t("updateCenter.source.kind.altStore")).tag(AppUpdateSource.Kind.altStore)
                Text(appModel.t("updateCenter.source.kind.github")).tag(AppUpdateSource.Kind.gitHub)
            }
            .pickerStyle(.segmented)
            .tint(p.accentSolid)

            if kind == .altStore {
                Text(appModel.t("updateCenter.source.altStoreHint"))
                    .font(.body(10.5)).foregroundStyle(p.inkSoft)
                TextField("https://example.com/apps.json", text: $url)
                    .textFieldStyle(.roundedBorder)
            } else {
                Text(appModel.t("updateCenter.source.githubHint"))
                    .font(.body(10.5)).foregroundStyle(p.inkSoft)
                TextField("owner/repo", text: $repo)
                    .textFieldStyle(.roundedBorder)
                if updates.installedApps.isEmpty {
                    TextField(appModel.t("updateCenter.source.bundleID"), text: $bundleID)
                        .textFieldStyle(.roundedBorder)
                } else {
                    Picker(appModel.t("updateCenter.source.linkedApp"), selection: $bundleID) {
                        Text(appModel.t("updateCenter.select.prompt")).tag("")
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
                Text(message).font(.body(10.5)).foregroundStyle(p.inkSoft)
            }
            Spacer()
            HStack {
                Spacer()
                Button(appModel.t("updateCenter.cancel")) { dismiss() }
                Button(isAdding ? appModel.t("updateCenter.add.busy") : appModel.t("updateCenter.add")) { add() }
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
                if updates.message?.hasPrefix(appModel.t("updateCenter.message.addedPrefix")) == true { dismiss() }
            }
        } else {
            updates.addGitHubSource(repo: repo, bundleID: bundleID, appName: appName)
            dismiss()
        }
    }
}

/// Confirmation panel for "update all": show the list before touching N apps at once.
private struct UpdateAllConfirmSheet: View {
    @Environment(\.colorScheme) private var scheme
    let count: Int
    let lines: [String]
    let onCancel: () -> Void
    let onConfirm: () -> Void
    let t: (String) -> String

    private var p: Palette { Palette(scheme: scheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(count)")
                .font(.display(22))
                .foregroundStyle(p.ink)
            Text(t("updateCenter.confirm.body"))
                .font(.body(11.5))
                .foregroundStyle(p.inkSoft)
                .padding(.top, 4)
                .padding(.bottom, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(lines.prefix(40).enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.data(9.5))
                            .foregroundStyle(p.ink)
                            .frame(height: 22, alignment: .leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .frame(maxHeight: 220)

            HStack(spacing: 8) {
                Spacer()
                Button(action: onCancel) {
                    Text(t("updateCenter.confirm.cancel"))
                        .font(.body(12.5, weight: .medium))
                        .frame(width: 88, height: 32)
                }
                .buttonStyle(.plain)
                Button(action: onConfirm) {
                    Text(t("updateCenter.confirm.confirm"))
                        .font(.body(12.5, weight: .semibold))
                        .frame(width: 88, height: 32)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p.signal))
                        .foregroundStyle(p.chalkOnSignal)
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 14)
        }
        .padding(20)
        .frame(width: 420)
    }
}
