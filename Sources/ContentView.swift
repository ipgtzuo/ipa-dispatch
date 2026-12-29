import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    private var updates: UpdateCenterModel { model.updates }
    @AppStorage("dispatch.theme") var appearance = 0
    @State private var consoleHeight: CGFloat = 170
    var body: some View {
        GeometryReader { area in
            let compact = area.size.height < 720
            let narrow = area.size.width < 1080
            splitView(compact:compact,collapsed:model.railOverride ?? narrow)
                .environment(\.shortWorkspace,compact)
                .onChange(of:narrow) { _,_ in model.railOverride=nil }
        }
        .ignoresSafeArea(.all,edges:.top)
        .frame(minWidth: 954, minHeight: 630)
        .tint(Hue.blue)
        .preferredColorScheme(appearance == 0 ? nil : (appearance == 1 ? .light : .dark))
        .background(WindowConfigurator())
        .onAppear {
            updates.onDownloaded = { url, _, install in
                model.addUpdate([url], install: install)
                model.page = .queue
            }
            updates.onBatchCompleted = { urls, install in
                model.addUpdate(urls, install: install)
                model.page = .queue
            }
        }
    }
    private func splitView(compact:Bool,collapsed:Bool) -> some View {
        HStack(spacing:0) {
            Rail(updates:updates,collapsed:collapsed).frame(width:collapsed ? 76 : 238).disabled(model.isImportingCertificate || model.showPassword)
            Divider()
            VStack(spacing:0) {
                navigationBar(compact:compact,collapsed:collapsed).disabled(model.showPassword)
                Divider()
                VStack(spacing:0) { workspace }.disabled(model.showPassword)
                if model.showPassword { Divider(); PasswordBar() }
            }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Hue.page)
        }
    }
    private func navigationBar(compact:Bool,collapsed:Bool) -> some View {
        let hint = collapsed ? model.tr("展开侧栏","Expand sidebar") : model.tr("折叠侧栏","Collapse sidebar")
        return HStack(spacing:14) {
            Button { model.railOverride = !collapsed } label:{
                Image(systemName:"sidebar.left").font(.system(size:16,weight:.medium))
                    .foregroundStyle(collapsed ? Hue.blue : Hue.muted).frame(width:28,height:28).contentShape(Rectangle())
            }.help(hint).accessibilityLabel(hint).keyboardShortcut("s",modifiers:[.command,.control])
            Divider().frame(height:16)
            Image(systemName:model.selectedDevice?.name.lowercased().contains("ipad") == true ? "ipad" : "iphone")
            Text(model.selectedDevice?.name ?? model.t("device.none")).fontWeight(.medium).lineLimit(1)
            if let device = model.selectedDevice {
                Circle().fill(device.connected ? Hue.green : Hue.muted).frame(width:6,height:6)
                Text(model.deviceConnectionText(device)).font(.callout).foregroundStyle(Hue.muted)
            }
            WindowDragSurface().frame(maxWidth:.infinity)
            if model.page == .queue {
                Button { model.showDetails=false; model.showConsole.toggle() } label: { Image(systemName:"terminal") }.help(model.t("log"))
                Button { model.toggleDetails() } label: { Image(systemName:model.showDetails ? "info.circle.fill" : "info.circle").foregroundStyle(model.showDetails ? Hue.blue : Hue.muted) }.help(model.tr("任务详情","Details"))
            }
        }.buttonStyle(.plain).padding(.horizontal,24).frame(height:compact ? 42 : 58)
    }

    @ViewBuilder private var workspace: some View {
        switch model.page {
        case .queue:
            QueueView()
            if model.showConsole { ConsolePanel(height:$consoleHeight) }
            if !model.showPassword { Divider(); ActionBar() }
        case .certificates: CertificateManagerPane()
        case .history: HistoryPane()
        case .settings: PreferencesPane(appearance:$appearance)
        case .updates: UpdateCenterView(updates:updates,appModel:model)
        }
    }
}

private struct ShortWorkspaceKey:EnvironmentKey { static let defaultValue=false }
extension EnvironmentValues {
    var shortWorkspace:Bool {
        get { self[ShortWorkspaceKey.self] }
        set { self[ShortWorkspaceKey.self]=newValue }
    }
}

struct InlinePanel<Content:View>:View {
    @Environment(\.shortWorkspace) private var compact
    @ViewBuilder let content:()->Content
    var body:some View {
        VStack(alignment:.leading,spacing:compact ? 6 : 9) { content() }
            .padding(.horizontal,12).padding(.vertical,compact ? 8 : 12)
            .frame(maxWidth:.infinity,alignment:.leading)
            .background(Hue.soft,in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(Hue.line))
    }
}

struct DispatchSlip:View {
    @EnvironmentObject var model:AppModel
    private var device:DeviceRecord? { model.selectedDevice }
    private var cert:CertificateRecord? { model.selectedCertificate }
    private var stamp:(String,Color) {
        if model.isInstalling { return (model.t("stamp.signing"),Hue.blue) }
        if !model.items.isEmpty && model.items.allSatisfy({$0.status == .done}) { return (model.t("stamp.dispatched"),Hue.green) }
        if model.canInstall { return (model.t("stamp.ready"),Hue.green) }
        return (model.t("stamp.waiting"),Hue.muted)
    }
    var body:some View {
        InlinePanel {
            HStack(alignment:.top,spacing:16) {
                VStack(alignment:.leading,spacing:3) {
                    Menu {
                        if model.devices.isEmpty { Text(model.t("device.noneAvailable")) }
                        ForEach(model.devices) { d in
                            Button { model.selectDevice(d.udid) } label:{
                                Label(d.name+" · "+model.deviceConnectionText(d),systemImage:d.udid == model.selectedDeviceID ? "checkmark" : "iphone")
                            }
                        }
                        Divider()
                        Button(model.t("device.refresh")) { Task { await model.refreshDevices() } }
                    } label:{ Label(device?.name ?? model.t("device.none"),systemImage:"iphone") }
                    Text(device?.udid ?? "—").truncationMode(.middle).help(device?.udid ?? "")
                    Text(model.deviceStateLabel).foregroundStyle(device?.connected == true ? Hue.green : Hue.muted)
                }.frame(maxWidth:.infinity,alignment:.leading)
                Divider()
                VStack(alignment:.leading,spacing:3) {
                    Menu {
                        ForEach(model.certificates) { c in
                            Button { model.selectCertificate(c.id) } label:{
                                Label((c.isBuiltIn ? model.t("cert.builtIn") : c.displayName)+" · "+c.expiryLabel,systemImage:c.id == model.selectedCertificateID ? "checkmark" : "checkmark.seal")
                            }.disabled(!(device.map{c.supports($0.udid)} ?? true))
                        }
                        Divider()
                        Button(model.t("cert.manage"),action:model.openCertificateManager)
                        Button(model.t("cert.import"),action:model.openImportCertificate)
                    } label:{ Label(cert.map{$0.isBuiltIn ? model.t("cert.builtIn") : $0.displayName} ?? model.t("profile.none"),systemImage:"checkmark.shield") }
                    Text([cert?.teamID,cert?.appID].compactMap{$0}.joined(separator:" · ")).truncationMode(.middle).help(cert?.appID ?? "")
                    if let c = cert {
                        Text(c.expiryLabel+" · "+(c.allDevices ? model.t("cert.allDevices") : c.provisionedDevices.count == 1 ? model.t("cert.deviceCount.one") : model.t("cert.deviceCount",String(c.provisionedDevices.count))))
                            .foregroundStyle(c.valid ? Hue.muted : Theme.danger)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
                Divider()
                VStack(alignment:.leading,spacing:3) {
                    Text("\(model.chosen.count) "+model.t(model.chosen.count == 1 ? "package.one":"package.many")+" · "+model.batchSizeLabel).font(.headline).foregroundStyle(.primary)
                    Text(model.t(model.status)).help(model.t(model.status))
                    Text(stamp.0+" · "+model.t("localSigning")).foregroundStyle(stamp.1)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.fixedSize(horizontal:false,vertical:true).lineLimit(1).menuStyle(.borderlessButton)
            Text(model.t("conflictNote")).font(.caption).lineLimit(1).help(model.t("conflictNote"))
        }.font(.system(size:12)).foregroundStyle(Hue.muted)
    }
}
