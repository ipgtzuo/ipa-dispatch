import SwiftUI
import AppKit

enum Hue {
    static let page = Color.dynamic(light:0xffffff,dark:0x202328)
    static let side = Color.dynamic(light:0xf3f5fa,dark:0x191c21)
    static let soft = Color.dynamic(light:0xf7f9fc,dark:0x272b32)
    static let blue = Color.dynamic(light:0x1464dc,dark:0x70acff)
    static let wash = Color.dynamic(light:0xdfebff,dark:0x203c61)
    static let green = Color.dynamic(light:0x087d58,dark:0x65dcaf)
    static let muted = Color.dynamic(light:0x657287,dark:0xabb5c5)
    static let line = Color.dynamic(light:0xe6e9ef,dark:0x363b44)
}

struct WorkspaceButton: ButtonStyle {
    @Environment(\.shortWorkspace) private var compact
    var primary = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size:13,weight:.medium)).lineLimit(1)
            .foregroundStyle(!enabled ? Hue.muted : primary ? Color.white : Color.primary)
            .padding(.horizontal,compact ? 11 : 14).frame(height:compact ? 30 : 36)
            .background(!enabled ? Hue.side : primary ? Color(hex:0x1464dc) : Hue.page)
            .clipShape(RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).stroke(primary && enabled ? Color.clear : Hue.line))
            .opacity(c.isPressed ? 0.72 : 1)
    }
}

struct PackageMark: View {
    let size: CGFloat
    private static let image = Bundle.main.url(forResource:"DispatchMark",withExtension:"png").flatMap { NSImage(contentsOf:$0) }
    var body: some View {
        Group {
            if let icon = Self.image {
                Image(nsImage:icon).resizable().interpolation(.high).scaledToFit()
            } else {
                Image(systemName:"shippingbox.fill").resizable().scaledToFit().foregroundStyle(Hue.blue)
            }
        }.frame(width:size*1.2,height:size*1.2).frame(width:size,height:size)
        .accessibilityLabel("IPA Dispatch")
    }
}

struct Rail: View {
    @Environment(\.shortWorkspace) private var compact
    @EnvironmentObject var m: AppModel
    @ObservedObject var updates: UpdateCenterModel
    let collapsed:Bool
    @State private var refreshing = false
    private var transfer: Bool { updates.isBatchUpdating || updates.downloadingUpdateID != nil }
    var body: some View {
        VStack(alignment:.leading,spacing:compact ? 8 : 12) {
            WindowDragSurface().frame(height:27)
            if collapsed {
                PackageMark(size:30).frame(maxWidth:.infinity).padding(.bottom,4).help("IPA Dispatch")
            } else {
            HStack {
                PackageMark(size:34)
                Text("IPA Dispatch").font(.system(size:18,weight:.bold))
                Text("2.0").font(.caption).foregroundStyle(Hue.muted)
            }.padding(.horizontal,6).padding(.bottom,6)
            }
            VStack(spacing:3) {
                entry(.queue,"tray.full",m.tr("安装清单","Queue"),m.items.count)
                entry(.updates,"arrow.triangle.2.circlepath",m.tr("更新中心","Updates"),updates.updates.count)
                entry(.certificates,"checkmark.shield",m.t("cert.manage"))
                entry(.history,"clock.arrow.circlepath",m.tr("任务历史","Task history"))
                entry(.settings,"gearshape",m.tr("偏好设置","Settings"))
            }
            Divider()
            HStack {
                if !collapsed { Text(m.tr("我的设备","My devices")); Spacer() }
                Button {
                    refreshing = true
                    Task { await m.refreshDevices(); refreshing = false }
                } label: {
                    if refreshing { ProgressView().controlSize(.small) } else { Image(systemName:"arrow.clockwise") }
                }.disabled(refreshing || m.isInstalling || transfer || updates.isScanning).help(m.t("refresh"))
            }.font(.system(size:collapsed ? 14 : 12,weight:.semibold)).foregroundStyle(Hue.muted).padding(.horizontal,9).frame(maxWidth:.infinity,minHeight:collapsed ? 24 : 16)
            ScrollView {
                VStack(alignment:.leading,spacing:4) {
                    if m.devices.isEmpty {
                        if collapsed {
                            Image(systemName:"iphone.slash").foregroundStyle(Hue.muted).frame(width:52,height:40)
                                .help(m.t("sidebar.noDevices")).accessibilityLabel(m.t("sidebar.noDevices"))
                        } else { Text(m.t("sidebar.noDevices")).foregroundStyle(.secondary).padding(9) }
                    }
                    ForEach(m.devices) { d in device(d) }
                }.disabled(m.isInstalling || transfer || updates.isScanning || refreshing)
            }
            Divider()
            if collapsed {
                certificatePicker.frame(width:52,height:36)
                    .overlay {
                        Image(systemName:m.certReady ? "checkmark.shield.fill" : "exclamationmark.shield")
                            .font(.system(size:19)).foregroundStyle(m.certReady ? Hue.green : Color.orange)
                            .accessibilityHidden(true).allowsHitTesting(false)
                    }
            } else { certificatePicker }
        }.buttonStyle(.plain).padding(.horizontal,collapsed ? 12 : 14).padding(.bottom,compact ? 9 : 16).background(Hue.side)
    }
    private func entry(_ page:AppModel.Page,_ symbol:String,_ title:String,_ count:Int = 0) -> some View {
        let active = m.page == page
        let blocked = (transfer && page != .updates) || ((page == .updates || page == .certificates) && !m.canLeaveQueue)
        return Button { m.go(page) } label: {
            if collapsed {
                Image(systemName:symbol).font(.system(size:17,weight:.medium))
                    .foregroundStyle(active ? Hue.blue : Hue.muted)
                    .frame(width:52,height:compact ? 38 : 42)
                    .background(active ? Hue.wash : Color.clear,in:RoundedRectangle(cornerRadius:10))
                    .overlay(alignment:.topTrailing) {
                        if count > 0 {
                            Text(count > 99 ? "99+" : String(count)).font(.system(size:10,weight:.semibold))
                                .foregroundStyle(.white).padding(.horizontal,4).frame(minWidth:15,minHeight:15)
                                .background(Color(hex:0x1464dc),in:Capsule()).offset(x:-1,y:1)
                        }
                    }.contentShape(Rectangle())
            } else {
            HStack(spacing:11) {
                Image(systemName:symbol).font(.system(size:15,weight:.medium)).frame(width:20)
                Text(title).font(.system(size:14,weight:active ? .semibold : .regular))
                Spacer()
                if count > 0 { Text(String(count)).font(.caption.monospacedDigit()).padding(.horizontal,7).padding(.vertical,2).background(Hue.page.opacity(0.8),in:Capsule()) }
            }.foregroundStyle(active ? Hue.blue : Color.primary)
            .padding(.horizontal,11).frame(height:compact ? 32 : 37).background(active ? Hue.wash : .clear,in:RoundedRectangle(cornerRadius:9))
            .contentShape(Rectangle())
            }
        }.disabled(blocked).help(count > 0 ? title+" · "+String(count) : title)
            .accessibilityLabel(title).accessibilityValue(count > 0 ? String(count) : "").accessibilityAddTraits(active ? .isSelected : [])
    }
    private var certificatePicker: some View {
        Menu {
            ForEach(m.orderedCertificates) { c in
                let compatible = m.selectedDevice.map { c.supports($0.udid) } ?? true
                let reason = !c.valid ? m.tr("已过期","Expired") : compatible ? c.expiryLabel : m.tr("不支持当前设备","Device unsupported")
                Button { m.selectCertificate(c.id) } label: {
                    Label((c.isBuiltIn ? m.t("cert.builtIn") : c.displayName) + " · " + reason,systemImage:c.id == m.selectedCertificateID ? "checkmark" : "checkmark.shield")
                }.disabled(!compatible || !c.valid)
            }
            Divider()
            Button(m.t("cert.import"),action:m.openImportCertificate).disabled(!m.canLeaveQueue || m.page == .updates)
        } label: {
            if collapsed {
                Color.clear.frame(width:52,height:36).contentShape(Rectangle())
            } else {
            HStack(spacing:10) {
                Image(systemName:m.certReady ? "checkmark.shield" : "exclamationmark.shield").font(.title2).foregroundStyle(m.certReady ? Hue.green : Color.orange)
                VStack(alignment:.leading,spacing:3) {
                    Text(m.selectedCertificate.map { $0.isBuiltIn ? m.t("cert.builtIn") : $0.displayName } ?? m.tr("选择签名证书","Select certificate")).lineLimit(1)
                    Text(m.selectedCertificate.map { c in
                        if !c.valid { return m.tr("已过期","Expired") }
                        if !m.certReady { return m.tr("不支持当前设备","Device unsupported") }
                        return m.tr("有效至 ","Expires ") + c.expiryLabel
                    } ?? m.t("sidebar.certificates")).font(.caption).foregroundStyle(Hue.muted)
                }
                Spacer()
                Image(systemName:"chevron.up.chevron.down").font(.caption)
            }.padding(8).contentShape(Rectangle())
            }
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).disabled(m.isInstalling || transfer)
            .accessibilityLabel(m.tr("选择签名证书","Select certificate"))
            .help(m.selectedCertificate.map { ($0.isBuiltIn ? m.t("cert.builtIn") : $0.displayName)+" · "+$0.expiryLabel } ?? m.tr("选择签名证书","Select certificate"))
    }
    func device(_ d: DeviceRecord) -> some View {
        let active = d.id == m.selectedDeviceID
        let tablet = d.name.lowercased().contains("ipad")
        let status = m.deviceConnectionText(d)
        let hint = d.name+" · "+status+"\n"+d.udid
        return Button { m.selectDevice(d.id) } label: {
            HStack(spacing:10) {
                Image(systemName:tablet ? "ipad" : "iphone")
                    .font(.system(size:22,weight:.medium)).foregroundStyle(active ? Hue.blue : Hue.muted)
                    .frame(width:28,height:30)
                    .overlay(alignment:.bottomTrailing) {
                        Circle().fill(d.connected ? Hue.green : Hue.muted).frame(width:9,height:9)
                            .overlay(Circle().strokeBorder(active ? Hue.wash : Hue.side,lineWidth:1.5))
                    }
                if !collapsed {
                    VStack(alignment:.leading,spacing:3) {
                        Text(d.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle)
                        Text(status).font(.caption).foregroundStyle(Hue.muted).lineLimit(1)
                    }
                    Spacer(minLength:0)
                    if active { Image(systemName:"checkmark").foregroundStyle(Hue.blue) }
                }
            }.padding(.horizontal,collapsed ? 0 : 10)
                .frame(maxWidth:.infinity,minHeight:collapsed ? 42 : (compact ? 46 : 54))
                .background(active ? Hue.wash : Color.clear,in:RoundedRectangle(cornerRadius:10))
                .contentShape(Rectangle())
        }.help(hint).accessibilityLabel(d.name).accessibilityValue(status)
            .accessibilityAddTraits(active ? .isSelected : [])
    }

}

struct QueueView: View {
    @Environment(\.shortWorkspace) private var compact
    @EnvironmentObject var m: AppModel
    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            PageTitle(title:m.tr("安装清单","Queue"),count:m.items.count) {
                if !m.items.isEmpty {
                    Button(action:m.clear) { Image(systemName:"trash") }.help(m.t("clear")).buttonStyle(.plain).foregroundStyle(Hue.muted).disabled(m.isInstalling)
                    imports
                }
            }
            VStack(alignment:.leading,spacing:compact ? 8 : 16) {
            if m.showURLDownload { URLImportBar() }
            if let error = m.error { ErrorBanner(text:m.t(error)) }
            if m.items.isEmpty {
                VStack(spacing:16) {
                    PackageMark(size:78)
                    Text(m.tr("将 IPA 拖到这里","Drop IPA files here")).font(.system(size:17,weight:.semibold))
                    Text(m.tr("支持一次添加多个文件，按清单顺序处理","Add multiple files to process in order")).foregroundStyle(Hue.muted)
                    imports.padding(.top,6)
                }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Hue.soft,in:RoundedRectangle(cornerRadius:14))
                .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(Hue.muted.opacity(0.4),style:StrokeStyle(lineWidth:1.4,dash:[6,5])))
            } else {
                table
            }
            if m.showDetails { DispatchSlip().disabled(m.isInstalling) }
            HStack(spacing:15) {
                check(m.selectedDevice?.connected == true,m.tr("设备已连接","Connected"),m.tr("设备未连接","Offline"))
                check(m.certReady,m.tr("证书有效","Certificate valid"),m.tr("检查证书","Check certificate"))
                check(m.filesReady,m.tr("文件检查通过","Files ready"),m.chosen.isEmpty ? m.tr("等待选择文件","Select files") : m.tr("检查文件","Check files"))
                Spacer(minLength:1)
                Button { m.toggleDetails() } label: {
                    HStack { Text(m.tr("任务详情","Details")); Image(systemName:m.showDetails ? "chevron.down":"chevron.up") }
                }.buttonStyle(.plain).foregroundStyle(Hue.blue)
            }.font(.system(size:12)).lineLimit(1)
            }.padding(.horizontal,24).padding(.bottom,compact ? 9 : 16)
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity).contentShape(Rectangle())
        .overlay { if m.isDropTargeted { RoundedRectangle(cornerRadius:14).strokeBorder(Hue.blue,lineWidth:2).padding(10).allowsHitTesting(false) } }
        .dropDestination(for:URL.self) { urls,_ in
            guard !m.isInstalling else { return false }
            m.add(urls)
            return true
        } isTargeted: { m.isDropTargeted = $0 }
    }
    func check(_ ready:Bool,_ yes:String,_ no:String) -> some View {
        HStack(spacing:4) {
            Image(systemName:ready ? "checkmark.circle" : "circle").foregroundStyle(ready ? Hue.green : Hue.muted)
            Text(ready ? yes : no).foregroundStyle(Hue.muted)
        }
    }
    var imports: some View {
        HStack(spacing:10) {
            Button { m.urlDownloadError = nil; m.showURLDownload.toggle() } label: { Label(m.tr("从 URL 添加","From URL"),systemImage:"link") }.buttonStyle(WorkspaceButton()).disabled(m.isDownloadingURL)
            Button(action:m.chooseFiles) { Label(m.items.isEmpty ? m.t("choose") : m.tr("添加 IPA","Add IPA"),systemImage:m.items.isEmpty ? "folder" : "plus") }.buttonStyle(WorkspaceButton(primary:true))
        }.disabled(m.isInstalling)
    }
    var table: some View {
        VStack(spacing:0) {
            HStack(spacing:12) {
                Toggle(m.tr("全选","Select all"),isOn:Binding(get:{m.chosen.count == m.items.count},set:{m.selectedItemIDs = $0 ? Set(m.items.map(\.id)) : []})).labelsHidden().toggleStyle(.checkbox).disabled(m.isInstalling)
                Text(m.tr("应用名称","Application")).frame(maxWidth:.infinity,alignment:.leading)
                Text(m.tr("版本","Version")).frame(width:76,alignment:.leading)
                Text(m.tr("大小","Size")).frame(width:84,alignment:.leading)
                Text(m.tr("状态","Status")).frame(width:94,alignment:.leading)
                Color.clear.frame(width:28,height:1)
            }.foregroundStyle(Hue.muted).font(.system(size:12)).padding(.horizontal,6).frame(height:compact ? 30 : 40)
            Divider()
            ScrollView {
                LazyVStack(spacing:0) {
                    ForEach(m.items) { item in
                        FileLine(item:item)
                    }
                    if !m.isInstalling {
                        Button(action:m.chooseFiles) {
                            Label(m.tr("拖入更多 IPA 文件，或点击添加","Drop more IPA files or click to add"),systemImage:"folder.badge.plus")
                                .foregroundStyle(Hue.muted).frame(maxWidth:.infinity).frame(height:compact ? 42 : 62).background(Hue.soft,in:RoundedRectangle(cornerRadius:12))
                                .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(Hue.muted.opacity(0.4),style:StrokeStyle(lineWidth:1,dash:[5,4])))
                        }.buttonStyle(.plain).padding(.top,compact ? 8 : 16)
                    }
                }
            }
        }
    }
}

struct FileLine: View {
    @Environment(\.shortWorkspace) private var compact
    @EnvironmentObject var m: AppModel
    let item: IPAItem
    @State var expanded = false
    @State var hovering = false
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            HStack(spacing:12) {
                Toggle(item.name,isOn:Binding(get:{m.selectedItemIDs.contains(item.id)},set:{ _ in m.toggleSelection(item.id) })).toggleStyle(.checkbox).labelsHidden().disabled(m.isInstalling)
                HStack(spacing:11) {
                    if let data = item.iconData, let icon = NSImage(data:data) {
                        Image(nsImage:icon).resizable().frame(width:38,height:38).clipShape(RoundedRectangle(cornerRadius:10))
                    } else { AppTile(initial:item.initial) }
                    VStack(alignment:.leading,spacing:5) {
                        Text(item.name).font(.system(size:14,weight:.semibold))
                        Text(item.bundleID.isEmpty ? item.url.lastPathComponent : item.bundleID).foregroundStyle(Hue.muted).font(.system(size:12)).truncationMode(.middle)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle()).onTapGesture { expanded.toggle() }.help(item.url.lastPathComponent)
                Text(item.version.isEmpty ? "—" : item.version).frame(width:76,alignment:.leading)
                Text(item.sizeLabel).frame(width:84,alignment:.leading)
                StatusStamp(status:item.status).frame(width:94,alignment:.leading)
                Menu {
                    Button(m.tr("应用详情与日志","Details and log")) { expanded.toggle() }
                    Button(m.tr("在 Finder 中显示","Reveal in Finder")) { NSWorkspace.shared.activateFileViewerSelecting([item.signedURL ?? item.url]) }
                    Button(m.tr("复制路径","Copy path")) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString((item.signedURL ?? item.url).path,forType:.string) }
                    if item.signedURL != nil {
                        Button(m.t("install.signed")) { m.installSigned(item) }.disabled(m.isInstalling || m.selectedDevice?.connected != true)
                        Button(m.t("edit.name")) { m.beginRename(item) }.disabled(m.isInstalling)
                    }
                    Divider()
                    Button(m.tr("移出清单","Remove")) { m.remove(item) }.disabled(m.isInstalling)
                } label: { Image(systemName:"ellipsis") }.menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width:28)
            }.lineLimit(1).padding(.horizontal,6).frame(height:compact ? 52 : 72)
            if m.editingItem?.id == item.id { RenameBar(item:item).disabled(m.isInstalling) }
            if let message = item.message, expanded || item.status == .failed {
                Text(message).font(.caption).foregroundStyle(item.status == .failed ? Theme.danger : Hue.muted).textSelection(.enabled)
            }
            if expanded {
                Text(item.url.path).font(.caption).textSelection(.enabled)
                if let logs = m.itemLogs[item.id], !logs.isEmpty { InlineLogView(entries:logs) }
            }
            Divider()
        }.background(hovering ? Hue.soft : .clear).onHover { hovering = $0 }
    }
}

struct ActionBar: View {
    @Environment(\.shortWorkspace) private var compact
    @EnvironmentObject var m: AppModel
    var body: some View {
        HStack(spacing:12) {
            if m.isInstalling {
                VStack(alignment:.leading,spacing:8) {
                    HStack {
                        Text(m.t(m.status)).lineLimit(1)
                        Spacer()
                        Text("\(m.ordinal)/\(m.batchCount) · \(Int(m.progress*100))%").monospacedDigit()
                    }
                    ProgressView(value:m.progress)
                }
                Button(m.stopAfterCurrent ? m.tr("正在收尾","Stopping…") : m.tr("本项完成后停止","Stop after current")) { m.stopAfterCurrent = true }
                    .buttonStyle(WorkspaceButton()).disabled(m.stopAfterCurrent || m.ordinal >= m.batchCount)
            } else {
                VStack(alignment:.leading,spacing:4) {
                    Text(m.tr("已选 \(m.chosen.count) 个应用","\(m.chosen.count) selected") + " · " + m.batchSizeLabel).fontWeight(.semibold)
                    if !m.summary.isEmpty { Text(m.summary).foregroundStyle(Hue.muted).font(.caption).help(m.summary) }
                    else if !m.canInstall { Text(m.reason(install:true)).foregroundStyle(Hue.muted).font(.caption) }
                }.lineLimit(1).frame(maxWidth:.infinity,alignment:.leading)
                if m.retryAvailable {
                    Button(m.tr("重试失败项","Retry failed"),action:m.retryFailed).buttonStyle(WorkspaceButton()).disabled(m.isDownloadingURL)
                }
                Button(m.selectedSignedCount > 0 ? m.t("install.selected",String(m.selectedSignedCount)) : m.t("install.signed")) {
                    if m.selectedSignedCount > 0 { m.installSelectedSigned() } else { m.chooseSignedIPAFiles() }
                }.buttonStyle(.plain).disabled(m.selectedDevice?.connected != true || m.isDownloadingURL)
                Button(m.t("sign.only"),action:m.requestSignOnly).buttonStyle(WorkspaceButton()).disabled(!m.canSignOnly).help(m.reason(install:false))
                Button(action:m.requestInstall) {
                    Label(m.tr("签名并安装","Sign & install") + (m.chosen.isEmpty ? "" : " (\(m.chosen.count))"),systemImage:"arrow.down.to.line")
                }.buttonStyle(WorkspaceButton(primary:true)).disabled(!m.canInstall).help(m.reason(install:true))
            }
        }.padding(.horizontal,24).frame(height:compact ? 52 : 72).background(Hue.soft)
    }
}
