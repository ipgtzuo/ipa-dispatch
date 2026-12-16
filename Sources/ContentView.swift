import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    private var updates: UpdateCenterModel { model.updates }
    @State private var showUpdates = false
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }

    var body: some View {
        ZStack {
            p.paper.ignoresSafeArea()
            HStack(spacing: 0) {
                TargetSidebar()
                    .frame(width: Theme.railWidth)
                VStack(spacing: 0) {
                    TopBar(showUpdates: $showUpdates)
                    HStack(alignment: .top, spacing: 20) {
                        ManifestPane()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        DispatchSlip()
                            .frame(width: Theme.listPanelWidth)
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 16)
                    .padding(.bottom, 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    BottomBar()
                        .padding(.horizontal, 28)
                        .padding(.bottom, 8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            // 配合 WindowConfigurator 的 .fullSizeContentView：忽略系统 titlebar 留下的
            // 顶部安全区，让 rail 从窗口最上沿开始，交通灯落在 rail 上。
            .ignoresSafeArea(.all, edges: .top)
        }
        .frame(minWidth: 1120, minHeight: 688)
        .background(WindowConfigurator())
        .sheet(isPresented: $model.showPassword) {
            PasswordSheet().environmentObject(model)
        }
        .sheet(isPresented: $model.showCertificates) {
            CertificateManagerSheet().environmentObject(model)
        }
        .sheet(isPresented: $model.showImportCertificate) {
            ImportCertificateSheet().environmentObject(model)
        }
        .sheet(isPresented: $model.showURLDownload) {
            URLImportSheet().environmentObject(model)
        }
        .sheet(item: $model.editingItem) { item in
            RenameItemSheet(item: item).environmentObject(model)
        }
        .sheet(isPresented: $showUpdates) {
            UpdateCenterView(updates: updates, appModel: model)
        }
        .onAppear {
            updates.onDownloaded = { url, _, installAfter in
                model.add([url])
                showUpdates = false
                if installAfter {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                        model.requestInstall()
                    }
                }
            }
            updates.onBatchCompleted = { urls, installAfter in
                model.add(urls)
                showUpdates = false
                if installAfter {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                        model.requestInstall()
                    }
                }
            }
        }
    }
}

private struct TopBar: View {
    @EnvironmentObject private var model: AppModel
    @Binding var showUpdates: Bool
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }

    var body: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 20)

            // 语言切换与刷新组成一对完全一致的 28px 工具按钮，留在右上角。
            // 左侧品牌区只放图标与标题，不再塞工具控件。
            HStack(spacing: 8) {
                TopToolButton(helpText: model.t("updateCenter.open")) {
                    showUpdates = true
                } label: {
                    Image(systemName: "arrow.down.app")
                }

                Menu {
                    Button {
                        model.setLanguage(.zh)
                    } label: {
                        HStack {
                            Image(systemName: model.language == .zh ? "checkmark" : " ")
                            Text(model.t("app.menu.languageZh"))
                        }
                    }
                    Button {
                        model.setLanguage(.en)
                    } label: {
                        HStack {
                            Image(systemName: model.language == .en ? "checkmark" : " ")
                            Text("English")
                        }
                    }
                } label: {
                    Text(model.language.shortLabel)
                        .font(.data(10.5, weight: .semibold))
                        .foregroundStyle(p.inkSoft)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(p.paperRaised)
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(p.line, lineWidth: 1)
                        )
                )
                .help(model.t("language"))

                TopToolButton(helpText: model.t("refresh")) {
                    Task { await model.refreshDevices() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.body(11, weight: .medium))
                }

            }
        }
        .padding(.trailing, 28)
        .padding(.top, 14)
        .padding(.bottom, 2)
        .frame(height: 56)
    }
}

private struct TargetSidebar: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                AppLogoMark(size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("IPA Dispatch")
                        .font(.display(19))
                        .foregroundStyle(p.railText)
                    Text(model.t("app.subtitle"))
                        .font(.body(10.5))
                        .foregroundStyle(p.railTextSecondary)
                }
                Spacer()
            }
            .padding(.bottom, 18)

            HStack(spacing: 6) {
                Text(model.t("sidebar.devices"))
                    .font(.body(11.5, weight: .semibold))
                    .foregroundStyle(p.railTextSecondary)
                Spacer()
            }
            .padding(.bottom, 8)

            if model.devices.isEmpty {
                Text(model.t("sidebar.noDevices"))
                    .font(.body(10.5))
                    .foregroundStyle(p.railTextSecondary)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 2) {
                    ForEach(model.devices) { device in
                        DeviceSidebarRow(device: device)
                    }
                }
            }

            Rectangle().fill(p.railHairline).frame(height: 1).padding(.vertical, 10)

            HStack(spacing: 6) {
                Text(model.t("sidebar.certificates"))
                    .font(.body(11.5, weight: .semibold))
                    .foregroundStyle(p.railTextSecondary)
                Spacer()
                Button {
                    model.openCertificateManager()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.body(10.5, weight: .semibold))
                        .foregroundStyle(p.railTextSecondary)
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(model.t("sidebar.manage"))
            }
            .padding(.bottom, 8)

            if model.certificates.isEmpty {
                Text(model.t("sidebar.noCertificates"))
                    .font(.body(10.5))
                    .foregroundStyle(p.railTextSecondary)
                    .padding(.vertical, 8)
            } else {
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(model.orderedCertificates) { cert in
                            CertificateSidebarRow(cert: cert)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                // 按实际行数定高：ScrollView 默认会尽量撑满可用高度，只给 maxHeight
                // 时，哪怕只有 1 个证书也会占满 132px，在「证书」和检查卡片间留空白。
                // 超过 3 行封顶并可滚动。
                .frame(height: min(CGFloat(model.certificates.count), CGFloat(3)) * 41)
            }

            // 侧栏内容整体顶部成组；内容不足时留白自然落在底部。
            ReadinessCard()
                .padding(.top, 14)
                .padding(.bottom, 10)
        }
        .padding(.horizontal, 20)
        .padding(.top, 40)
        .padding(.bottom, 14)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.railGradient)
    }
}

/// 把「为什么还不能安装」直接摆在侧栏，而不是让用户去猜底部按钮为何是灰的。
private struct ReadinessCard: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }

    private var checks: [(String, Bool)] {
        let device = model.selectedDevice
        let deviceText = model.t("check.device")
            + (device?.connected == true ? " · " + model.transportLabel(device!) : "")
        return [
            (deviceText, device?.connected ?? false),
            (model.t("check.cert"), model.selectedCertificate?.valid ?? false),
            (model.t("check.packages"),
             !model.items.isEmpty && !model.isReading && !model.items.contains { $0.bundleID.isEmpty })
        ]
    }

    private var passedCount: Int { checks.filter { $0.1 }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Text(model.t("check.title"))
                    .font(.body(11.5, weight: .semibold))
                    .foregroundStyle(p.railText)
                Spacer()
                Text("\(passedCount)/\(checks.count)")
                    .font(.data(9.5, weight: .semibold))
                    .foregroundStyle(passedCount == checks.count ? p.railVerified : p.railTextSecondary)
            }

            ForEach(Array(checks.enumerated()), id: \.offset) { _, check in
                HStack(spacing: 8) {
                    Image(systemName: check.1 ? "checkmark.circle.fill" : "circle")
                        .font(.body(10.5, weight: .semibold))
                        .foregroundStyle(check.1 ? p.railVerified : p.railText)
                    Text(check.0)
                        .font(.body(10.5))
                        .foregroundStyle(check.1 ? p.railTextSecondary : p.railText)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                }
            }

            Text(model.canInstall ? model.t("check.allReady") : model.t("check.hint"))
                .font(.body(9.5))
                .foregroundStyle(model.canInstall ? p.railVerified : p.railText)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(p.railField)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(p.railHairline, lineWidth: 1)
                )
        )
    }
}

private struct DeviceSidebarRow: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    let device: DeviceRecord
    private var p: Palette { Palette(scheme: scheme) }
    private var selected: Bool { device.udid == model.selectedDeviceID }

    var body: some View {
        Button {
            model.selectDevice(device.udid)
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(device.connected ? p.railVerified : p.railTextMuted)
                    .frame(width: 6, height: 6)
                VStack(alignment: .leading, spacing: 1) {
                    Text(device.name)
                        .font(.body(12.5, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? p.railText : p.railTextSecondary)
                        .lineLimit(1)
                    Text(device.connected ? model.deviceConnectionText(device) : model.t("device.notConnected"))
                        .font(.body(10.5))
                        .foregroundStyle(device.connected ? p.railVerified.opacity(0.82) : p.railText)
                        .lineLimit(1)
                }
                Spacer(minLength: 2)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.body(8.5, weight: .bold))
                        .foregroundStyle(p.railText)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(selected ? p.railSelection : Color.clear)
            )
            .overlay(alignment: .leading) {
                if selected {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(p.signal)
                        .frame(width: 2, height: 18)
                }
            }
        }
        .buttonStyle(.plain)
        .help(device.udid)
    }
}

private struct CertificateSidebarRow: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    let cert: CertificateRecord
    private var p: Palette { Palette(scheme: scheme) }
    private var selected: Bool { cert.id == model.selectedCertificateID }
    private var compatible: Bool {
        guard let device = model.selectedDevice else { return true }
        return cert.supports(device.udid)
    }

    var body: some View {
        Button {
            model.selectCertificate(cert.id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: cert.valid ? "checkmark.seal.fill" : "xmark.seal.fill")
                    .font(.body(11, weight: .medium))
                    .foregroundStyle(cert.valid ? p.railVerified : p.railDanger)
                VStack(alignment: .leading, spacing: 1) {
                    Text(cert.isBuiltIn ? model.t("cert.builtIn") : cert.displayName)
                        .font(.body(11.5, weight: selected ? .semibold : .regular))
                        .foregroundStyle(selected ? p.railText : p.railTextSecondary)
                        .lineLimit(1)
                    Text(cert.expiryLabel)
                        .font(.data(9.5))
                        .foregroundStyle(p.railText)
                }
                Spacer(minLength: 2)
                if !compatible {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.body(8.5, weight: .semibold))
                        .foregroundStyle(p.railDanger.opacity(0.82))
                } else if selected {
                    Image(systemName: "checkmark")
                        .font(.body(8.5, weight: .bold))
                        .foregroundStyle(p.railText)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(selected ? p.railSelection : Color.clear)
            )
            .overlay(alignment: .leading) {
                if selected {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(p.signal)
                        .frame(width: 2, height: 18)
                }
            }
            .opacity(compatible ? 1 : 0.55)
        }
        .buttonStyle(.plain)
        .disabled(!compatible)
        .help(compatible ? cert.teamID : model.t("device.incompatible"))
    }
}

private struct DeviceMenu: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    private var device: DeviceRecord? { model.selectedDevice }

    var body: some View {
        Menu {
            if model.devices.isEmpty {
                Text(model.t("device.noneAvailable"))
            } else {
                ForEach(model.devices) { item in
                    Button {
                        model.selectDevice(item.udid)
                    } label: {
                        HStack {
                            Image(systemName: item.udid == model.selectedDeviceID ? "checkmark" : (item.connected ? "iphone" : "iphone.slash"))
                            Text(item.name)
                            Text(item.connected
                                 ? (item.state.lowercased().contains("paired") ? model.t("device.pairedLocal") : model.deviceConnectionText(item))
                                 : model.t("device.notConnected"))
                        }
                    }
                }
            }
            Divider()
            Button {
                Task { await model.refreshDevices() }
            } label: {
                Label(model.t("device.refresh"), systemImage: "arrow.clockwise")
            }
        } label: {
            StatusChip(
                icon: "iphone",
                title: device?.name ?? model.t("device.none"),
                detail: model.deviceStateLabel,
                active: device?.connected ?? false
            )
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .frame(maxWidth: 205, alignment: .leading)
    }
}

private struct CertificateMenu: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    private var cert: CertificateRecord? { model.selectedCertificate }

    var body: some View {
        Menu {
            if model.certificates.isEmpty {
                Text(model.t("cert.none"))
            } else {
                ForEach(model.certificates) { item in
                    let compatible = model.selectedDevice.map { item.supports($0.udid) } ?? true
                    Button {
                        model.selectCertificate(item.id)
                    } label: {
                        HStack {
                            Image(systemName: item.id == model.selectedCertificateID ? "checkmark" : (compatible ? "checkmark.seal" : "xmark.seal"))
                            Text(item.isBuiltIn ? model.t("cert.builtIn") : item.displayName)
                            Text(item.expiryLabel)
                        }
                    }
                    .disabled(!compatible)
                }
            }
            Divider()
            Button { model.openCertificateManager() } label: {
                Label(model.t("cert.manage"), systemImage: "lock.shield")
            }
            Button { model.openImportCertificate() } label: {
                Label(model.t("cert.import"), systemImage: "square.and.arrow.down")
            }
        } label: {
            StatusChip(
                icon: "checkmark.seal",
                title: cert.map { $0.isBuiltIn ? model.t("cert.builtIn") : $0.displayName } ?? model.t("cert.none"),
                detail: cert.map { $0.valid ? model.t("cert.validTo", $0.expiryLabel) : model.t("cert.unavailable") } ?? model.t("cert.unavailable"),
                active: cert?.valid ?? false
            )
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .frame(maxWidth: 235, alignment: .leading)
    }
}

/// 顶栏工具按钮：语言切换与刷新共用同一套尺寸、底色和描边，保证成对时外观完全一致。
/// 语言只有中/英两种，点一下直接切换，不再用下拉菜单（Menu 的 borderlessButton
/// 样式会吃掉自定义背景，导致两个按钮一个有框、一个没框）。
private struct TopToolButton<Label: View>: View {
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    let helpText: String
    let action: () -> Void
    private let content: () -> Label

    init(helpText: String,
         action: @escaping () -> Void,
         @ViewBuilder label: @escaping () -> Label) {
        self.helpText = helpText
        self.action = action
        self.content = label
    }

    var body: some View {
        Button(action: action) {
            content()
                .foregroundStyle(p.inkSoft)
                .frame(width: 28, height: 28)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(p.paperRaised)
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(p.line, lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
        .help(helpText)
    }
}

private struct ManifestPane: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }

    private var countLabel: String {
        if model.items.isEmpty { return model.t("packages.none") }
        if model.items.count == 1 { return model.t("packages.one") }
        return model.t("packages.n", String(model.items.count))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(model.t("manifest"))
                    .font(.display(28))
                    .foregroundStyle(p.ink)
                // 计数徽章贴在标题旁，不再和右栏「0 个 IPA」重复表达空状态
                Text(countLabel)
                    .font(.data(9.5))
                    .foregroundStyle(p.inkSoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(p.card)
                            .overlay(Capsule().stroke(p.line, lineWidth: 1))
                    )
                Spacer()
                if !model.items.isEmpty {
                    Text(model.t("manifest.order"))
                        .font(.body(10.5))
                        .foregroundStyle(p.inkFaint)
                }
            }
            Text(model.t("manifest.subtitle"))
                .font(.body(12.5))
                .foregroundStyle(p.inkSoft)
                .padding(.top, 2)
                .padding(.bottom, 14)

            if let error = model.error {
                ErrorBanner(text: model.t(error))
                    .padding(.bottom, 14)
            }

            if model.items.isEmpty {
                // 空状态占满主区，避免下方出现整片无内容的留白
                DropZone()
                    .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
                            ManifestRow(item: item, index: index)
                        }
                        AddRow()
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panelSurface()
        .contentShape(Rectangle())
        .dropDestination(for: URL.self) { urls, _ in
            model.add(urls)
            return true
        } isTargeted: { isTargeted in
            model.isDropTargeted = isTargeted
        }
    }
}

private struct DispatchSlip: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }

    private var device: DeviceRecord? { model.selectedDevice }
    private var cert: CertificateRecord? { model.selectedCertificate }

    private var stamp: (String, Color) {
        if model.isInstalling { return (model.t("stamp.signing"), p.signal) }
        if !model.items.isEmpty && model.items.allSatisfy({ $0.status == .done }) {
            return (model.t("stamp.dispatched"), p.verified)
        }
        if model.canInstall { return (model.t("stamp.ready"), p.verified) }
        return (model.t("stamp.waiting"), p.inkFaint)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.t("dispatch.title"))
                        .font(.display(17))
                        .foregroundStyle(p.ink)
                    Text(model.t("dispatch.no", String(format: "%03d", model.items.count)))
                        .font(.data(9.5))
                        .foregroundStyle(p.inkFaint)
                }
                Spacer()
                // 状态与签名方式合并成一枚胶囊，底部不再留孤立的注脚
                StampView(label: stamp.0, color: stamp.1, note: model.t("localSigning"))
            }
            .padding(.bottom, 14)

            SlipSection(title: model.t("destination")) {

                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "iphone")
                        .font(.body(22, weight: .light))
                        .foregroundStyle(p.ink)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(device?.name ?? model.t("device.none"))
                            .font(.body(14, weight: .semibold))
                            .foregroundStyle(p.ink)
                        Text(device?.udid ?? "—")
                            .font(.data(10.5))
                            .foregroundStyle(p.inkSoft)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .help(device?.udid ?? "")
                        HStack(spacing: 6) {
                            Circle()
                                .fill(device?.connected == true ? p.verified : p.inkFaint)
                                .frame(width: 5, height: 5)
                            Text(model.deviceStateLabel)
                                .font(.body(10.5))
                                .foregroundStyle(device?.connected == true ? p.verified : p.inkSoft)
                        }
                    }
                }
                    .contentShape(Rectangle())
                    .frame(minHeight: 44, alignment: .topLeading)

                .overlay(alignment: .topLeading) {
                    Menu {
                        if model.devices.isEmpty {
                            Text(model.t("device.noneAvailable"))
                        } else {
                            ForEach(model.devices) { item in
                                Button {
                                    model.selectDevice(item.udid)
                                } label: {
                                    HStack {
                                        Image(systemName: item.udid == model.selectedDeviceID ? "checkmark" : (item.connected ? "iphone" : "iphone.slash"))
                                        Text(item.name)
                                        Text(item.connected
                                             ? (item.state.lowercased().contains("paired") ? model.t("device.pairedLocal") : model.deviceConnectionText(item))
                                             : model.t("device.notConnected"))
                                    }
                                }
                            }
                        }
                        Divider()
                        Button {
                            Task { await model.refreshDevices() }
                        } label: {
                            Label(model.t("device.refresh"), systemImage: "arrow.clockwise")
                        }

                    } label: {
                        Color.clear
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }

            SlipRule()

            SlipSection(title: model.t("signing")) {

                VStack(alignment: .leading, spacing: 6) {
                    Text(cert.map { $0.isBuiltIn ? model.t("cert.builtIn") : $0.displayName } ?? model.t("profile.none"))
                        .font(.body(12.5, weight: .medium))
                        .foregroundStyle(p.ink)
                        .lineLimit(2)
                    HStack(spacing: 6) {
                        Text(model.t("team"))
                            .font(.body(10.5))
                            .foregroundStyle(p.inkFaint)
                        Text(cert?.teamID.isEmpty == false ? cert!.teamID : "—")
                            .font(.data(10.5))
                            .foregroundStyle(p.inkSoft)
                    }
                    Text(cert?.appID.isEmpty == false ? cert!.appID : "—")
                        .font(.data(9.5))
                        .foregroundStyle(p.inkSoft)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(cert?.appID ?? "")
                    HStack(spacing: 6) {
                        Text(cert?.valid == true ? model.t("validUntil") : model.t("expired"))
                            .font(.body(10.5))
                            .foregroundStyle(p.inkFaint)
                        Text(cert?.expiryLabel ?? "—")
                            .font(.data(10.5))
                            .foregroundStyle(cert?.valid == true ? p.verified : p.danger)
                    }
                    if let cert {
                        Text(cert.allDevices
                             ? model.t("cert.allDevices")
                             : (cert.provisionedDevices.count == 1
                                ? model.t("cert.deviceCount.one")
                                : model.t("cert.deviceCount", String(cert.provisionedDevices.count))))
                            .font(.body(10.5))
                            .foregroundStyle(p.inkFaint)
                    }
                }
                    .contentShape(Rectangle())
                    .frame(minHeight: 44, alignment: .topLeading)

                .overlay(alignment: .topLeading) {
                    Menu {
                        if model.certificates.isEmpty {
                            Text(model.t("cert.none"))
                        } else {
                            ForEach(model.certificates) { item in
                                let compatible = model.selectedDevice.map { item.supports($0.udid) } ?? true
                                Button {
                                    model.selectCertificate(item.id)
                                } label: {
                                    HStack {
                                        Image(systemName: item.id == model.selectedCertificateID ? "checkmark" : (compatible ? "checkmark.seal" : "xmark.seal"))
                                        Text(item.isBuiltIn ? model.t("cert.builtIn") : item.displayName)
                                        Text(item.expiryLabel)
                                    }
                                }
                                .disabled(!compatible)
                            }
                        }
                        Divider()
                        Button { model.openCertificateManager() } label: {
                            Label(model.t("cert.manage"), systemImage: "lock.shield")
                        }
                        Button { model.openImportCertificate() } label: {
                            Label(model.t("cert.import"), systemImage: "square.and.arrow.down")
                        }

                    } label: {
                        Color.clear
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            }

            SlipRule()

            SlipSection(title: model.t("thisRun")) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(model.items.count)")
                            .font(.display(28))
                            .foregroundStyle(p.ink)
                        Text(model.items.count == 1 ? model.t("package.one") : model.t("package.many"))
                            .font(.body(11.5))
                            .foregroundStyle(p.inkSoft)
                        Spacer()
                        Text(model.batchSizeLabel)
                            .font(.data(10.5))
                            .foregroundStyle(p.inkSoft)
                    }
                    Rectangle().fill(p.line).frame(height: 1)
                    Text(model.t("conflictNote"))
                        .font(.body(10.5))
                        .foregroundStyle(p.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(p.card)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(p.line, lineWidth: 1)
                        )
                )
            }

        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .panelSurface()
    }
}

private struct SlipSection<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    let content: Content
    private var p: Palette { Palette(scheme: scheme) }

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle().fill(p.signal).frame(width: 5, height: 5)
                Text(title.uppercased())
                    .font(.body(11.5, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(p.ink)
            }
            content
        }
        .padding(.vertical, 14)
    }
}

private struct SlipRule: View {
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    var body: some View {
        Rectangle().fill(p.line.opacity(0.82)).frame(height: 1)
    }
}

private struct BottomBar: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }

    /// 显式告诉用户「还差什么」，而不是只给一个灰色按钮
    private var nextHint: String {
        if model.items.isEmpty { return model.t("next.addPackages") }
        if model.isReading { return model.t("status.reading") }
        if !(model.selectedDevice?.connected ?? false) { return model.t("next.connectDevice") }
        if !(model.selectedCertificate?.valid ?? false) { return model.t("next.selectCert") }
        if let device = model.selectedDevice, let cert = model.selectedCertificate,
           !cert.supports(device.udid) { return model.t("next.incompatible") }
        return model.t("next.addPackages")
    }

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(model.isInstalling ? p.signal : (model.canInstall ? p.verified : p.inkFaint))
                        .frame(width: 6, height: 6)
                    Text(model.t(model.status))
                        .font(.body(11.5, weight: .medium))
                        .foregroundStyle(p.ink)
                        .lineLimit(1)
                    if !model.canInstall && !model.isInstalling {
                        Text("·").foregroundStyle(p.inkFaint)
                        Text(nextHint)
                            .font(.body(11.5))
                            .foregroundStyle(p.ink)
                            .lineLimit(1)
                    }
                }
                if model.isInstalling || model.progress > 0 {
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(p.line)
                            Capsule()
                                .fill(p.signal)
                                .frame(width: proxy.size.width * model.progress)
                        }
                    }
                    .frame(width: 250, height: 3)
                }
            }

            Spacer()

            Button {
                model.requestSignOnly()
            } label: {
                Label(model.t("sign.only"), systemImage: "signature")
                    .lineLimit(1)
                    .fixedSize()
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(!model.canSignOnly)
            .help(model.canSignOnly ? model.t("sign.only.help") : model.t("error.profile"))

            Button {
                if model.selectedSignedCount > 0 {
                    model.installSelectedSigned()
                } else {
                    model.chooseSignedIPAFiles()
                }
            } label: {
                Label(model.selectedSignedCount > 0
                      ? model.t("install.selected", String(model.selectedSignedCount))
                      : model.t("install.signed"),
                      systemImage: "square.and.arrow.down")
                    .lineLimit(1)
                    .fixedSize()
            }
            .buttonStyle(SecondaryButtonStyle())
            .disabled(model.isInstalling || !(model.selectedDevice?.connected ?? false))
            .help(model.selectedDevice?.connected == true
                  ? model.t("install.signed") + " · " + model.transportLabel(model.selectedDevice!)
                  : model.t("device.notConnected"))

            if !model.items.isEmpty && !model.isInstalling {
                Button { model.clear() } label: {
                    Label(model.t("clear"), systemImage: "trash")
                }
                    .buttonStyle(SecondaryButtonStyle())
            }

            Button {
                model.requestInstall()
            } label: {
                HStack(spacing: 8) {
                    if model.isInstalling {
                        ProgressView().controlSize(.small).tint(p.chalkOnSignal)
                    }
                    Text(model.installButtonTitle)
                }
            }
            .buttonStyle(PrimaryButtonStyle(enabled: model.canInstall || model.isInstalling))
            .disabled(!model.canInstall && !model.isInstalling)
            .help((!model.canInstall && !model.isInstalling ? nextHint : model.t("install"))
                  + (model.selectedDevice?.connected == true
                     ? " · " + model.transportLabel(model.selectedDevice!) : ""))
            .keyboardShortcut(.return, modifiers: .command)
        }
        .padding(.vertical, 6)
    }
}
