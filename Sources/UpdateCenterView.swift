import SwiftUI

struct UpdateCenterView: View {
    @Environment(\.shortWorkspace) private var compact
    @ObservedObject var updates: UpdateCenterModel
    @ObservedObject var appModel: AppModel
    @State private var tab = 1
    @State private var query = ""
    @State private var selection = Set<UUID>()
    @State private var confirmAll = false
    @State private var matching: InstalledApp?
    @State private var removal: AppUpdateSource?
    @State private var expanded: String?
    @State private var firstScan = true
    private func tr(_ zh:String,_ en:String) -> String { appModel.tr(zh,en) }
    private var device: DeviceRecord? { appModel.selectedDevice }
    private var downloading: Bool { updates.isBatchUpdating || updates.downloadingUpdateID != nil }
    private var busy: Bool { downloading || updates.isScanning }
    private var canInstall: Bool { device?.connected == true && appModel.certReady && !appModel.isInstalling }
    private var names: [String] {
        [tr("可更新","Updates"),tr("已安装","Installed"),tr("未匹配","Unmatched"),tr("更新源","Sources"),tr("扫描日志","Scan log")]
    }
    private var unmapped: [InstalledApp] {
        updates.installedApps.filter { !updates.matched.contains($0.bundleID) }
    }
    private var visible: [InstalledApp] {
        let apps = tab == 0 ? updates.updates.map(\.app) : tab == 2 ? unmapped : updates.installedApps
        let q = query.trimmingCharacters(in:.whitespacesAndNewlines)
        return apps.filter { q.isEmpty || $0.name.localizedCaseInsensitiveContains(q) || $0.bundleID.localizedCaseInsensitiveContains(q) }
    }
    private var selected: [AppUpdate] { updates.updates.filter { selection.contains($0.id) } }
    private var map: [String:AppUpdate] { Dictionary(updates.updates.map { ($0.app.bundleID,$0) },uniquingKeysWith:{ a,_ in a }) }
    private var visibleIDs: Set<UUID> {
        let ids = Set(visible.map(\.bundleID))
        return Set(updates.updates.filter { ids.contains($0.app.bundleID) && $0.downloadURL != nil }.map(\.id))
    }
    private func scan() async {
        guard !busy else { return }
        selection.removeAll()
        expanded = nil
        await updates.scan(deviceID:device?.connected == true ? device?.id : nil)
        if case .some = device, updates.lastScan == nil, device?.connected == true {
            await appModel.refreshDevices()
        }
        if firstScan && !updates.updates.isEmpty && tab == 1 { tab = 0 }
        firstScan = false
    }
    var body: some View {
        VStack(spacing:0) {
            categories.disabled(removal != nil || confirmAll)
            Divider()
            Group {
                if confirmAll {
                    VStack(alignment:.leading,spacing:16) {
                        Label(appModel.t("updateCenter.confirm.confirm") + " (\(updates.updates.count))",systemImage:"arrow.triangle.2.circlepath").font(.headline)
                        Text(appModel.t("updateCenter.confirm.body")).foregroundStyle(Hue.muted)
                        ScrollView {
                            LazyVStack(spacing:0) {
                                ForEach(updates.updates) { update in
                                    HStack {
                                        Text(update.app.name).fontWeight(.semibold)
                                        Spacer()
                                        Text(update.versionLine).foregroundStyle(Hue.muted)
                                    }.frame(height:48)
                                    Divider()
                                }
                            }
                        }
                        HStack {
                            Spacer()
                            Button(appModel.t("updateCenter.confirm.cancel")) { confirmAll=false }.buttonStyle(WorkspaceButton()).keyboardShortcut(.cancelAction)
                            Button(appModel.t("updateCenter.confirm.confirm")) {
                                confirmAll=false
                                if canInstall && !busy { updates.upgrade(updates.updates,installAfter:true) }
                            }.buttonStyle(WorkspaceButton(primary:true)).disabled(!canInstall || busy || updates.updates.isEmpty)
                        }
                    }.padding(24)
                } else if let app = matching {
                    GitHubMatchPane(app:app,updates:updates,appModel:appModel,dismiss:{ matching = nil },manual:{
                        matching = nil
                        appModel.showAddSource = true
                    }).id(app.id)
                } else {
                    listing.disabled(removal != nil)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Hue.page)
        }
        .safeAreaInset(edge:.bottom,spacing:0) {
            if let source = removal {
                RemovalBar(title:tr("移除更新源？","Remove source?"),name:source.name,action:tr("移除","Remove"),cancel:{removal=nil}) {
                    removal=nil
                    updates.removeSource(source)
                }
            }
        }
        .tint(Hue.blue)
        .task(id:device?.connected == true ? device?.id : nil) {
            matching = nil
            confirmAll=false
            removal=nil
            selection.removeAll()
            while updates.isScanning {
                do { try await Task.sleep(nanoseconds:100_000_000) } catch { return }
            }
            if !Task.isCancelled { await scan() }
        }
        .onChange(of:tab) { _,_ in query = ""; expanded = nil; selection.removeAll() }
        .onChange(of:query) { _,_ in selection.formIntersection(visibleIDs) }
        .onChange(of:updates.sources) { _,_ in Task { await scan() } }
    }
    private var listing: some View {
            VStack(spacing:0) {
                if appModel.showAddSource {
                    AddUpdateSourceView(updates:updates,appModel:appModel) { appModel.showAddSource=false }
                        .padding(.horizontal,24).padding(.top,8)
                }
                toolbar
                Divider()
                if tab == 3 { sourceList }
                else if tab == 4 { logList }
                else { applications }
                Divider()
                footer
            }.background(Hue.page)
        }
    private var categories: some View {
        VStack(alignment:.leading,spacing:0) {
            PageTitle(title:tr("更新中心","Updates"),count:nil) {
                if let date = updates.lastScan {
                    Text(tr("上次检查 ","Last check ") + date.formatted(date:.omitted,time:.shortened)).font(.caption).foregroundStyle(Hue.muted)
                }
                Button { matching = nil; appModel.showAddSource.toggle() } label: {
                    Label(appModel.showAddSource ? tr("收起","Collapse") : appModel.t("updateCenter.source.add"),systemImage:appModel.showAddSource ? "chevron.up":"plus")
                }.buttonStyle(WorkspaceButton(primary:!appModel.showAddSource)).disabled(appModel.addingSource || (busy && !appModel.showAddSource))
            }
            HStack(spacing:4) {
                category(0,updates.updates.count)
                category(1,updates.installedApps.count)
                category(2,unmapped.count)
                category(3,updates.sources.count)
                category(4,nil)
            }.padding(.horizontal,24).padding(.bottom,compact ? 7 : 12)
        }
    }
    private func category(_ index:Int,_ count:Int?) -> some View {
        let active = matching == nil && tab == index
        return Button { matching = nil; tab = index } label: {
            HStack(spacing:6) {
                Text(names[index]).fontWeight(active ? .semibold : .regular)
                if let count { Text(String(count)).font(.caption.monospacedDigit()) }
            }.lineLimit(1).padding(.horizontal,12).frame(height:compact ? 30 : 36)
            .foregroundStyle(active ? Hue.blue : Hue.muted)
            .background(active ? Hue.wash : Color.clear,in:RoundedRectangle(cornerRadius:8)).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
    private var toolbar: some View {
        HStack(spacing:14) {
            if tab > 2 { Text(names[tab]).fontWeight(.semibold) }
            if tab <= 2 {
                WorkspaceSearch(placeholder:tr("应用名称或 Bundle ID","App or bundle ID"),query:$query)
            }
            Spacer()
            if tab == 4 { Button(appModel.t("updateCenter.log.clear")) { updates.clearScanLog() }.disabled(busy) }
            Button { Task { await scan() } } label: {
                Label(tr("检查更新","Check now"),systemImage:"arrow.clockwise")
            }.buttonStyle(WorkspaceButton()).disabled(busy || device?.connected != true)
        }.padding(.horizontal,24).frame(height:compact ? 44 : 60)
    }
    @ViewBuilder private var applications: some View {
        if updates.isScanning {
            VStack(spacing:16) {
                ProgressView()
                Text(tr("正在检查设备与更新源…","Checking device and sources…")).font(.headline)
                Text(updates.scanLog.last ?? "").foregroundStyle(Hue.muted).lineLimit(1).padding(.horizontal)
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        } else if device?.connected != true {
            placeholder("iphone.slash",tr("请先连接设备","Connect a device"),tr("通过 USB 或 Wi-Fi 连接后，在左侧选择目标设备。","Connect via USB or Wi-Fi, then select a device."))
        } else if updates.lastScan == nil {
            placeholder("exclamationmark.triangle",tr("无法读取应用","Unable to read apps"),updates.message ?? "")
        } else if visible.isEmpty {
            if !query.isEmpty { placeholder("magnifyingglass",appModel.t("updateCenter.apps.noMatch"),tr("请尝试其他名称或标识符。","Try another name or identifier.")) }
            else if tab == 0 && updates.sources.isEmpty { placeholder("square.stack.3d.up",tr("添加第一个更新源","Add a source"),tr("支持 AltStore JSON 和 GitHub Releases。","Supports AltStore JSON and GitHub Releases.")) }
            else if tab == 0 && !updates.failedSources.isEmpty { placeholder("exclamationmark.triangle",tr("部分更新源未响应","Some sources failed"),tr("请在更新源中检查连接，再重新扫描。","Review sources and scan again.")) }
            else { placeholder("checkmark.circle",tab == 0 ? tr("没有可用更新","No updates found") : tr("暂无应用","No apps here"),tr("已检查当前设备和已配置的来源。","Checked this device and configured sources.")) }
        } else {
            appTable
        }
    }
    @ViewBuilder private func placeholder(_ icon:String,_ title:String,_ subtitle:String) -> some View {
        if appModel.showAddSource {
            HStack(spacing:12) {
                Image(systemName:icon).font(.title2).foregroundStyle(Hue.blue)
                VStack(alignment:.leading,spacing:4) {
                    Text(title).fontWeight(.semibold)
                    Text(subtitle).font(.system(size:12)).foregroundStyle(Hue.muted).lineLimit(2)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        } else {
        VStack(spacing:14) {
            Image(systemName:icon).font(.system(size:34,weight:.medium)).foregroundStyle(Hue.blue).frame(width:78,height:78).background(Hue.wash,in:Circle())
            Text(title).font(.system(size:17,weight:.semibold))
            Text(subtitle).foregroundStyle(Hue.muted).multilineTextAlignment(.center).frame(maxWidth:440)
            if tab != 3 && updates.sources.isEmpty && device?.connected == true {
                Button(appModel.t("updateCenter.source.add")) { appModel.showAddSource = true }.buttonStyle(WorkspaceButton(primary:true)).disabled(busy)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    }
    private var appTable: some View {
        let lookup = map
        let ids = visibleIDs
        return VStack(spacing:0) {
            HStack(spacing:10) {
                Toggle(tr("全选","Select all"),isOn:Binding(get:{ !ids.isEmpty && ids.isSubset(of:selection) },set:{selection = $0 ? ids : []}))
                    .labelsHidden().toggleStyle(.checkbox).disabled(ids.isEmpty || busy).frame(width:18)
                Text(tr("应用","Application")).frame(maxWidth:.infinity,alignment:.leading)
                Text(tr("版本","Version")).frame(width:135,alignment:.leading)
                Text(tr("来源","Source")).frame(width:130,alignment:.leading)
                Text(tr("操作","Action")).frame(width:100)
            }.font(.system(size:12)).foregroundStyle(Hue.muted).frame(height:compact ? 30 : 40)
            Divider()
            ScrollView {
                LazyVStack(spacing:0) {
                    ForEach(visible) { app in
                        appRow(app,lookup[app.bundleID])
                        Divider()
                    }
                }
            }
        }.padding(.horizontal,24)
    }
    private func appRow(_ app:InstalledApp,_ update:AppUpdate?) -> some View {
        let known = updates.matched.contains(app.bundleID)
        let source = updates.sources.first { $0.bundleID == app.bundleID }
        return VStack(alignment:.leading,spacing:0) {
            HStack(spacing:10) {
                Group {
                    if let u = update {
                        Toggle(app.name,isOn:Binding(get:{ selection.contains(u.id) },set:{ if $0 { selection.insert(u.id) } else { selection.remove(u.id) } }))
                            .labelsHidden().toggleStyle(.checkbox).disabled(busy || u.downloadURL == nil)
                    } else { Color.clear }
                }.frame(width:18,height:18)
                HStack(spacing:11) {
                    AppTile(initial:String(app.name.prefix(1)).uppercased())
                    VStack(alignment:.leading,spacing:4) {
                        Text(app.name).font(.system(size:14,weight:.semibold))
                        Text(app.bundleID).font(.system(size:12)).foregroundStyle(Hue.muted).truncationMode(.middle)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                .onTapGesture { expanded = expanded == app.id ? nil : app.id }.help(app.bundleID)
                VStack(alignment:.leading,spacing:4) {
                    Text(app.version.isEmpty ? tr("版本未知","Unknown") : app.version).foregroundStyle(update == nil ? Color.primary : Hue.muted)
                    if let u = update { Text("→ " + u.latestVersion).foregroundStyle(Hue.blue).fontWeight(.semibold) }
                }.frame(width:135,alignment:.leading)
                Text(update?.sourceName ?? source?.name ?? (known ? "AltStore" : tr("未匹配","Unmatched")))
                    .font(.callout).foregroundStyle(Hue.muted).frame(width:130,alignment:.leading)
                    .help(update?.sourceName ?? source?.name ?? "")
                if let u = update {
                    Menu {
                        Button(appModel.t("updateCenter.download.install")) { updates.download(u,installAfter:true) }.disabled(!canInstall)
                        Button(appModel.t("updateCenter.download.only")) { updates.download(u,installAfter:false) }
                        Button(tr("版本说明","Release notes")) { expanded = expanded == app.id ? nil : app.id }
                    } label: { Text(appModel.t("updateCenter.update")) }.frame(width:100).disabled(busy)
                } else {
                    Button { matching = app } label: { Text(tr("匹配来源","Match source")).foregroundStyle(Hue.blue) }
                        .buttonStyle(.plain).frame(width:100).disabled(busy)
                }
            }.lineLimit(1).frame(height:compact ? 52 : 72)
            if expanded == app.id {
                VStack(alignment:.leading,spacing:6) {
                    Text(app.bundleID + "  ·  Build " + app.bundleVersion)
                    if let u = update {
                        Text(u.sourceName + "  " + (u.sizeLabel ?? ""))
                        Text(u.notes ?? tr("暂无版本说明","No release notes"))
                    }
                }.font(.callout).textSelection(.enabled).padding(14).frame(maxWidth:.infinity,alignment:.leading).background(Hue.soft,in:RoundedRectangle(cornerRadius:10)).padding(.bottom,8)
            }
        }
    }
    @ViewBuilder private var sourceList: some View {
        if updates.sources.isEmpty {
            placeholder("square.stack.3d.up",tr("还没有更新源","No sources yet"),appModel.t("updateCenter.source.altStoreHint"))
        } else {
            ScrollView {
                LazyVStack(spacing:0) {
                    ForEach(updates.sources) { s in
                        HStack(spacing:14) {
                            Image(systemName:s.kind == .gitHub ? "chevron.left.forwardslash.chevron.right" : "shippingbox")
                                .foregroundStyle(Hue.blue).frame(width:38,height:38).background(Hue.wash,in:RoundedRectangle(cornerRadius:10))
                            VStack(alignment:.leading,spacing:5) {
                                Text(s.name).fontWeight(.semibold)
                                Text(s.subtitle).font(.caption).foregroundStyle(Hue.muted).lineLimit(1).truncationMode(.middle).help(s.subtitle)
                            }
                            Spacer()
                            if updates.failedSources.contains(s.id) { Text(tr("检查失败","Failed")).foregroundStyle(Theme.danger) }
                            Text(s.kind == .gitHub ? "GitHub" : "AltStore").font(.caption).foregroundStyle(Hue.muted)
                            Button { removal = s } label: { Image(systemName:"trash") }.buttonStyle(.plain).disabled(busy)
                        }.padding(.vertical,compact ? 7 : 15)
                        Divider()
                    }
                }.padding(.horizontal,24)
            }
        }
    }
    private var logList: some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:10) {
                ForEach(Array(updates.scanLog.enumerated()),id:\.offset) { i,line in
                    HStack(alignment:.top) {
                        Text(String(format:"%03d",i+1)).foregroundStyle(Hue.muted)
                        Text(line).textSelection(.enabled)
                    }.font(.system(size:12,design:.monospaced))
                }
            }.frame(maxWidth:.infinity,alignment:.leading).padding(20)
        }
    }
    private var footer: some View {
        VStack(alignment:.leading,spacing:9) {
            if let error = updates.downloadError { Text(error).foregroundStyle(Theme.danger).lineLimit(2) }
            if !updates.failedSources.isEmpty && tab < 3 {
                Button { tab = 3 } label: {
                    Label(tr("\(updates.failedSources.count) 个来源检查失败，查看详情","\(updates.failedSources.count) source checks failed"),systemImage:"exclamationmark.triangle")
                }.buttonStyle(.plain).foregroundStyle(Theme.danger)
            }
            HStack(spacing:11) {
                if downloading {
                    VStack(alignment:.leading,spacing:6) {
                        Text(updates.isBatchUpdating ? updates.batchStatus : tr("正在下载","Downloading")).lineLimit(1)
                        ProgressView(value:updates.downloadProgress)
                    }
                    Text(ByteCountFormatter.string(fromByteCount:Int64(updates.downloadSpeed),countStyle:.file)+"/s").monospacedDigit()
                    Button(appModel.t("updateCenter.cancel")) { updates.isBatchUpdating ? updates.cancelBatch() : updates.cancelDownload() }.buttonStyle(WorkspaceButton())
                } else if tab < 3 {
                    VStack(alignment:.leading,spacing:4) {
                        Text(appModel.t("updateCenter.count.selected",String(selected.count),String(visibleIDs.count))).fontWeight(.medium)
                        if !canInstall { Text(appModel.t("updateCenter.needsDeviceAndCert")).font(.caption).foregroundStyle(Hue.muted) }
                    }
                    Spacer()
                    if tab != 2 && query.isEmpty {
                        Button(appModel.t("updateCenter.updateAll")) { confirmAll = true }.buttonStyle(.plain)
                            .disabled(updates.updates.isEmpty || !canInstall || busy)
                    }
                    Button(appModel.t("updateCenter.download.only")) { updates.upgrade(selected,installAfter:false) }
                        .buttonStyle(WorkspaceButton()).disabled(selected.isEmpty || busy)
                    Button(tr("更新所选","Update selected") + " (\(selected.count))") { updates.upgrade(selected,installAfter:true) }
                        .buttonStyle(WorkspaceButton(primary:true)).disabled(selected.isEmpty || !canInstall || busy)
                } else {
                    Text(tab == 3 ? tr("已配置 \(updates.sources.count) 个来源","\(updates.sources.count) sources") : appModel.t("updateCenter.count.logLines",String(updates.scanLog.count))).foregroundStyle(Hue.muted)
                    Spacer()

                }
            }
        }.padding(.horizontal,24).padding(.vertical,compact ? 9 : 18).background(Hue.soft)
    }
}
private struct GitHubMatchPane: View {
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    let app: InstalledApp
    @ObservedObject var updates: UpdateCenterModel
    @ObservedObject var appModel: AppModel
    let dismiss: () -> Void
    @State private var query: String
    @State private var results: [GitHubRepoHit] = []
    @State private var page = 1
    @State private var isSearching = false
    @State private var searched = false
    @State private var error: String?
    @State private var isLoadingMore = false

    let manual: () -> Void
    init(app: InstalledApp, updates: UpdateCenterModel, appModel: AppModel, dismiss:@escaping () -> Void, manual:@escaping () -> Void) {
        self.dismiss = dismiss
        self.manual = manual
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
                        .font(.system(size:12)).foregroundStyle(p.inkSoft).lineLimit(1)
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
                Button(appModel.t("updateCenter.source.manual")) { manual() }
                    .buttonStyle(.borderless)
                    .font(.system(size:12))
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
                    Text(appModel.t("updateCenter.github.page", String(page))).font(.system(size:12)).foregroundStyle(p.inkSoft)
                    Button(appModel.t("updateCenter.page.next")) { Task { await search(page: page + 1) } }
                        .disabled(results.count < 10 || isSearching)
                    Spacer()
                    Text(appModel.tr("也可以手动添加仓库","You can also add a repository manually"))
                        .font(.body(9.5)).foregroundStyle(p.inkFaint)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .task { await search(page: 1) }
    }

    private func isRecommended(_ hit: GitHubRepoHit) -> Bool {
        let n = app.name.lowercased()
        return hit.fullName.lowercased().contains(n) || (hit.description ?? "").lowercased().contains(n)
    }

    private func use(_ hit: GitHubRepoHit) {
        updates.addGitHubSource(repo: hit.fullName, bundleID: app.bundleID, appName: app.name)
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
    let dismiss: () -> Void
    @Environment(\.colorScheme) private var scheme
    private var p: Palette { Palette(scheme: scheme) }
    @State private var kind = AppUpdateSource.Kind.altStore
    @State private var url = ""
    @State private var repo = ""
    @State private var bundleID = ""
    @State private var appName = ""
    @State private var feedback:String?
    private var isAdding:Bool { appModel.addingSource }

    var body: some View {
        InlinePanel {
            HStack(spacing:10) {
                Picker(appModel.t("updateCenter.source.kind"),selection:$kind) {
                    Text("AltStore JSON").tag(AppUpdateSource.Kind.altStore)
                    Text("GitHub").tag(AppUpdateSource.Kind.gitHub)
                }.pickerStyle(.segmented).labelsHidden().frame(width:186)
                    .onChange(of:kind) { _,_ in feedback=nil }
            if kind == .altStore {
                TextField("https://example.com/apps.json", text: $url)
                    .textFieldStyle(.plain).padding(.horizontal,10).frame(height:36).background(Hue.page,in:RoundedRectangle(cornerRadius:8)).overlay(RoundedRectangle(cornerRadius:8).stroke(Hue.line))
            } else {
                TextField("owner/repo", text: $repo)
                    .textFieldStyle(.plain).padding(.horizontal,10).frame(height:36).background(Hue.page,in:RoundedRectangle(cornerRadius:8)).overlay(RoundedRectangle(cornerRadius:8).stroke(Hue.line))
                if updates.installedApps.isEmpty {
                    TextField(appModel.t("updateCenter.source.bundleID"), text: $bundleID)
                        .textFieldStyle(.plain).padding(.horizontal,10).frame(height:36).background(Hue.page,in:RoundedRectangle(cornerRadius:8)).overlay(RoundedRectangle(cornerRadius:8).stroke(Hue.line))
                } else {
                    Picker(appModel.t("updateCenter.source.linkedApp"), selection: $bundleID) {
                        Text(appModel.t("updateCenter.select.prompt")).tag("")
                        ForEach(updates.installedApps) { app in
                            Text("\(app.name) · \(app.bundleID)").tag(app.bundleID)
                        }
                    }
                    .labelsHidden().frame(maxWidth:190)
                    .onChange(of: bundleID) { _, value in
                        appName = updates.installedApps.first(where: { $0.bundleID == value })?.name ?? ""
                    }
                }
            }

                Button(isAdding ? appModel.t("updateCenter.add.busy") : appModel.t("updateCenter.add")) { add() }.buttonStyle(WorkspaceButton(primary:true))
                    .disabled(isAdding || (kind == .altStore ? url.isEmpty : (repo.isEmpty || bundleID.isEmpty)))
            }.disabled(isAdding)
            let hint = appModel.t(kind == .altStore ? "updateCenter.source.altStoreHint":"updateCenter.source.githubHint")
            Text(feedback ?? hint).font(.system(size:12)).foregroundStyle(feedback == nil ? Hue.muted : Theme.danger)
                .lineLimit(2).help(feedback ?? hint)
        }
    }

    private func add() {
        if kind == .altStore {
            appModel.addingSource = true
            Task {
                await updates.addAltStoreSource(url)
                appModel.addingSource = false
                feedback = updates.message
                if updates.message?.hasPrefix(appModel.t("updateCenter.message.addedPrefix")) == true { dismiss() }
            }
        } else {
            updates.addGitHubSource(repo: repo, bundleID: bundleID, appName: appName)
            feedback = updates.message
            if updates.message != appModel.t("updateCenter.source.repoFormat") && updates.message != appModel.t("updateCenter.source.linkApp") { dismiss() }
        }
    }
}
