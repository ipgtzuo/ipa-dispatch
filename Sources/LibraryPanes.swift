import SwiftUI
import AppKit

struct PageTitle<Trailing:View>: View {
    @Environment(\.shortWorkspace) private var compact
    let title:String
    let count:Int?
    @ViewBuilder var trailing: () -> Trailing
    var body:some View {
        HStack(spacing:10) {
            Text(title).font(.system(size:compact ? 20 : 24,weight:.bold))
            if let count {
                Text(String(count)).fontWeight(.semibold).monospacedDigit().foregroundStyle(Hue.muted)
                    .padding(.horizontal,8).padding(.vertical,4).background(Hue.side,in:RoundedRectangle(cornerRadius:6))
            }
            Spacer()
            trailing()
        }.frame(minHeight:compact ? 30 : 36).padding(.horizontal,24).padding(.top,compact ? 10 : 20).padding(.bottom,compact ? 8 : 16)
    }
}

private struct ListTools:View {
    @Environment(\.shortWorkspace) private var compact
    let filters:[String]
    @Binding var filter:Int
    @Binding var query:String
    let placeholder:String
    var body:some View {
        HStack(spacing:4) {
            ForEach(filters.indices,id:\.self) { i in
                Button { filter = i } label: {
                    Text(filters[i]).fontWeight(filter == i ? .semibold : .regular).lineLimit(1)
                        .padding(.horizontal,12).frame(height:compact ? 30 : 36)
                        .foregroundStyle(filter == i ? Hue.blue : Hue.muted)
                        .background(filter == i ? Hue.wash : .clear,in:RoundedRectangle(cornerRadius:8))
                }.buttonStyle(.plain)
            }
            Spacer(minLength:8)
            WorkspaceSearch(placeholder:placeholder,query:$query)
        }.padding(.horizontal,24).padding(.bottom,compact ? 7 : 12)
        Divider()
    }
}

private struct LibraryEmpty: View {
    let icon:String
    let title:String
    let note:String
    var body:some View {
        VStack(spacing:13) {
            Image(systemName:icon).font(.system(size:34,weight:.medium)).foregroundStyle(Hue.blue)
                .frame(width:78,height:78).background(Hue.wash,in:Circle())
            Text(title).font(.system(size:17,weight:.semibold))
            Text(note).foregroundStyle(Hue.muted).multilineTextAlignment(.center).frame(maxWidth:430)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
}

private struct PaneFoot:View {
    @Environment(\.shortWorkspace) private var compact
    let symbol:String
    let text:String
    var body:some View {
        Divider()
        HStack(spacing:8) {
            Image(systemName:symbol)
            Text(text).lineLimit(2)
            Spacer()
        }.font(.system(size:12)).foregroundStyle(Hue.muted).padding(.horizontal,24).frame(height:compact ? 34 : 50).background(Hue.soft)
    }
}

struct StateTag:View {
    let text:String
    let color:Color
    let icon:String
    var body:some View {
        HStack(spacing:4) { Image(systemName:icon); Text(text) }
            .font(.system(size:11,weight:.medium)).foregroundStyle(color).lineLimit(1)
            .padding(.horizontal,8).padding(.vertical,5).background(color.opacity(0.10),in:Capsule())
    }
}

struct CertificateManagerPane: View {
    @Environment(\.shortWorkspace) private var compact
    @EnvironmentObject var m:AppModel
    @State private var filter = 0
    @State private var query = ""
    @State private var deleteTarget:CertificateRecord?
    private func usable(_ c:CertificateRecord)->Bool {
        c.valid && (m.selectedDevice.map { c.supports($0.udid) } ?? true)
    }
    private var results:[CertificateRecord] {
        let q = query.trimmingCharacters(in:.whitespacesAndNewlines)
        return m.orderedCertificates.filter { c in
            let fields = [c.displayName,c.profileName,c.teamID,c.appID,c.isBuiltIn ? m.t("cert.builtIn") : ""]
            return (filter == 0 || (filter == 1 ? usable(c) : !usable(c))) &&
                (q.isEmpty || fields.contains { $0.localizedCaseInsensitiveContains(q) })
        }
    }
    var body:some View {
        VStack(spacing:0) {
            Group {
            PageTitle(title:m.t("cert.manage"),count:m.certificates.count) {
                Button { if m.showImport { m.showImport=false } else { m.openImportCertificate() } } label:{
                    Label(m.showImport ? m.tr("收起","Collapse") : m.t("cert.import"),systemImage:m.showImport ? "chevron.up":"plus")
                }.buttonStyle(WorkspaceButton(primary:!m.showImport)).disabled(m.isImportingCertificate)
            }
            ListTools(filters:[m.tr("全部","All"),m.tr("可用","Available"),m.tr("不可用","Unavailable")],filter:$filter,query:$query,placeholder:m.tr("证书名称、团队或 App ID","Certificate, team or App ID"))
            if m.showImport {
                ImportCertificatePane().padding(.horizontal,24).padding(.top,8).disabled(m.isImportingCertificate)
            }
            if m.showImport && results.isEmpty { Spacer(minLength:0) }
            else if m.certificates.isEmpty {
                LibraryEmpty(icon:"checkmark.shield",title:m.tr("还没有签名证书","No certificates yet"),note:m.tr("点击右上角「导入证书」，选择 P12 文件和描述文件。","Import a P12 file and a provisioning profile to sign apps."))
            } else if results.isEmpty {
                LibraryEmpty(icon:"magnifyingglass",title:m.tr("没有匹配的证书","No matching certificates"),note:m.tr("更换筛选条件或搜索关键词。","Try a different filter or search term."))
            } else {
                HStack(spacing:12) {
                    Text(m.tr("证书与团队","Certificate and team")).frame(maxWidth:.infinity,alignment:.leading)
                    Text(m.tr("有效期至","Expires")).frame(width:93,alignment:.leading)
                    Text(m.tr("状态","Status")).frame(width:108,alignment:.leading)
                    Text(m.tr("操作","Actions")).frame(width:107)
                }.font(.system(size:12)).foregroundStyle(Hue.muted).frame(height:compact ? 30 : 40).padding(.horizontal,24)
                Divider().padding(.horizontal,24)
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(results) { cert in
                            CertificateLine(c:cert) { deleteTarget = cert }.disabled(m.isImportingCertificate)
                            Divider()
                        }
                    }.padding(.horizontal,24)
                }
            }
            }.disabled(deleteTarget != nil)
            if let target = deleteTarget {
                Divider()
                RemovalBar(title:m.t("cert.delete.confirm"),name:target.displayName,action:m.t("common.delete"),cancel:{deleteTarget=nil}) {
                    deleteTarget=nil
                    m.deleteCertificate(target)
                }
            } else if !m.showImport {
            PaneFoot(symbol:"lock.shield",text:m.tr("证书保存在本机。展开证书可查看 App ID 和支持的设备。","Certificates stay on this Mac. Expand a row to view the App ID and devices."))
        }
        }
    }
}

private struct CertificateLine:View {
    @Environment(\.shortWorkspace) private var compact
    @EnvironmentObject var m:AppModel
    let c:CertificateRecord
    let remove:()->Void
    @State private var expanded = false
    private var active:Bool { c.id == m.selectedCertificateID }
    private var compatible:Bool { m.selectedDevice.map { c.supports($0.udid) } ?? true }
    private var soon:Bool { (c.expires?.timeIntervalSinceNow ?? .infinity) < 30*86400 }
    private var title:String { c.isBuiltIn ? m.t("cert.builtIn") : c.displayName }
    private var scope:String {
        if c.allDevices { return m.t("cert.allDevices") }
        if c.provisionedDevices.isEmpty { return m.t("cert.noDevices") }
        return c.provisionedDevices.map { id in m.devices.first(where:{$0.udid == id})?.name ?? String(id.suffix(6)) }.joined(separator:" · ")
    }
    @ViewBuilder private var status:some View {
        if !c.valid { StateTag(text:c.expires == nil ? m.tr("无效","Invalid") : m.t("expired"),color:Theme.danger,icon:"xmark.circle") }
        else if !compatible { StateTag(text:m.tr("设备不兼容","Incompatible"),color:Theme.danger,icon:"exclamationmark.circle") }
        else if soon { StateTag(text:m.tr("即将到期","Expires soon"),color:Color.dynamic(light:0xa45a04,dark:0xffb45b),icon:"clock") }
        else { StateTag(text:m.tr("可用","Available"),color:Hue.green,icon:"checkmark.circle") }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:0) {
            HStack(spacing:12) {
                Button { expanded.toggle() } label: {
                    HStack(spacing:10) {
                        Image(systemName:expanded ? "chevron.down" : "chevron.right").font(.caption).foregroundStyle(Hue.muted).frame(width:11)
                        Image(systemName:c.isBuiltIn ? "lock.shield" : "checkmark.seal").font(.system(size:17,weight:.medium))
                            .foregroundStyle(active ? Hue.blue : Hue.muted).frame(width:38,height:38).background(active ? Hue.wash : Hue.side,in:RoundedRectangle(cornerRadius:10))
                        VStack(alignment:.leading,spacing:5) {
                            Text(title).font(.system(size:14,weight:.semibold))
                            Text("Team ID · " + c.teamID).font(.system(size:12)).foregroundStyle(Hue.muted)
                        }.lineLimit(1)
                    }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                }.buttonStyle(.plain).help(title)
                Text(c.expiryLabel).monospacedDigit().frame(width:93,alignment:.leading)
                status.frame(width:108,alignment:.leading)
                HStack(spacing:8) {
                    if active {
                        Label(m.tr("已选","Selected"),systemImage:"checkmark").foregroundStyle(Hue.blue).font(.callout)
                    } else {
                        Button(m.tr("选择","Select")) { m.selectCertificate(c.id) }.buttonStyle(WorkspaceButton()).disabled(!c.valid || !compatible)
                    }
                    Spacer(minLength:0)
                    if !c.isBuiltIn {
                        Button(role:.destructive,action:remove) { Image(systemName:"trash").foregroundStyle(Hue.muted) }.buttonStyle(.plain).help(m.t("common.delete"))
                    }
                }.frame(width:107)
            }.frame(height:compact ? 52 : 72)
            if expanded {
                VStack(alignment:.leading,spacing:8) {
                    Text("App ID   " + c.appID)
                    Text(m.tr("描述文件   ","Profile   ") + c.profileName)
                    Text(m.tr("支持设备   ","Devices   ") + scope)
                }.font(.callout).textSelection(.enabled).padding(14).frame(maxWidth:.infinity,alignment:.leading)
                    .background(Hue.soft,in:RoundedRectangle(cornerRadius:10)).padding(.bottom,12)
            }
        }
    }
}

struct TaskSummary: Identifiable {
    let id:Int
    let raw:String
    let timestamp:String
    let device:String
    let action:String
    let counts:String
    let apps:String
    let failed:Bool
    let stopped:Bool
    let recognized:Bool
    init(index:Int,record:String) {
        id = index
        raw = record
        let lines = record.components(separatedBy:"\n")
        let first = (lines.first ?? "").components(separatedBy:"  ")
        timestamp = first.first ?? ""
        device = first.dropFirst().joined(separator:"  ")
        let summary = lines.count > 1 ? lines[1] : ""
        let parts = summary.components(separatedBy:" · ")
        action = parts.first ?? ""
        counts = parts.dropFirst().joined(separator:" · ")
        apps = lines.dropFirst(2).joined(separator:" ")
        failed = summary.range(of:#"失败\s*[1-9]|\b[1-9]\d* failed"#,options:.regularExpression) != nil
        stopped = summary.contains("未执行") || summary.contains("skipped")
        recognized = summary.contains("成功") || summary.contains("succeeded")
    }
}

struct HistoryPane:View {
    @Environment(\.shortWorkspace) private var compact
    @EnvironmentObject var m:AppModel
    @State private var query = ""
    @State private var filter = 0
    @State private var expanded:String?
    private var results:[TaskSummary] {
        let q = query.trimmingCharacters(in:.whitespacesAndNewlines)
        return m.history.enumerated().map { TaskSummary(index:$0.offset,record:$0.element) }.filter { row in
            let included = filter == 0 || (filter == 1 && row.recognized && !row.failed && !row.stopped) ||
                (filter == 2 && row.failed) || (filter == 3 && row.stopped)
            return included && (q.isEmpty || row.raw.localizedCaseInsensitiveContains(q))
        }
    }
    var body:some View {
        VStack(spacing:0) {
            PageTitle(title:m.tr("任务历史","Task history"),count:m.history.count) {
                Label(m.tr("最近优先","Newest first"),systemImage:"arrow.down").font(.callout).foregroundStyle(Hue.muted)
            }
            ListTools(filters:[m.tr("全部","All"),m.tr("成功","Succeeded"),m.tr("含失败项","Failures"),m.tr("已停止","Stopped")],filter:$filter,query:$query,placeholder:m.tr("搜索应用、设备或日期","App, device or date"))
            if m.history.isEmpty {
                LibraryEmpty(icon:"clock.arrow.circlepath",title:m.tr("暂无任务记录","No tasks yet"),note:m.tr("完成签名或安装后，可在这里查看应用、时间和执行结果。","Signing and installation results appear here after each task."))
            } else if results.isEmpty {
                LibraryEmpty(icon:"magnifyingglass",title:m.tr("未找到任务","No matching tasks"),note:m.tr("试试其他应用名称或筛选条件。","Try another app name or filter."))
            } else {
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(results) { row in
                            historyRow(row)
                            Divider()
                        }
                    }.padding(.horizontal,24)
                }
            }
            PaneFoot(symbol:"internaldrive",text:m.tr("本机保留最近 100 次任务摘要。","The latest 100 task summaries are stored on this Mac."))
        }
    }
    @ViewBuilder private func tag(_ row:TaskSummary) -> some View {
        if row.failed { StateTag(text:m.tr("含失败项","Failures"),color:Theme.danger,icon:"exclamationmark.circle") }
        else if row.stopped { StateTag(text:m.tr("已停止","Stopped"),color:Hue.muted,icon:"stop.circle") }
        else if row.recognized { StateTag(text:m.tr("成功","Succeeded"),color:Hue.green,icon:"checkmark.circle") }
        else { StateTag(text:m.tr("记录","Record"),color:Hue.muted,icon:"clock") }
    }
    private func historyRow(_ row:TaskSummary) -> some View {
        let open = expanded == row.raw
        return VStack(alignment:.leading,spacing:0) {
            Button { expanded = open ? nil : row.raw } label: {
                HStack(spacing:13) {
                    Image(systemName:row.device.isEmpty ? "signature" : "arrow.down.to.line")
                        .font(.system(size:17,weight:.medium)).foregroundStyle(Hue.blue).frame(width:38,height:38).background(Hue.wash,in:RoundedRectangle(cornerRadius:10))
                    VStack(alignment:.leading,spacing:5) {
                        Text(row.apps.isEmpty ? row.action : row.apps).font(.system(size:14,weight:.semibold))
                        Text([row.action,row.device].filter{!$0.isEmpty}.joined(separator:" · ")).font(.callout).foregroundStyle(Hue.muted)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    VStack(alignment:.trailing,spacing:5) {
                        Text(row.timestamp)
                        Text(row.counts).foregroundStyle(Hue.muted)
                    }.font(.caption).monospacedDigit()
                    tag(row).frame(width:96,alignment:.trailing)
                    Image(systemName:open ? "chevron.down" : "chevron.right").font(.caption).foregroundStyle(Hue.muted)
                }.lineLimit(1).frame(height:compact ? 52 : 72).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if open {
                HStack(alignment:.top) {
                    Text(row.raw).textSelection(.enabled).lineSpacing(5)
                    Spacer()
                    Button { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(row.raw,forType:.string) } label: {
                        Label(m.tr("复制摘要","Copy summary"),systemImage:"doc.on.doc")
                    }.buttonStyle(.plain).foregroundStyle(Hue.blue)
                }.padding(14).background(Hue.soft,in:RoundedRectangle(cornerRadius:10)).padding(.bottom,12)
            }
        }
    }
}

struct PreferencesPane:View {
    @Environment(\.shortWorkspace) private var compact
    @EnvironmentObject var m:AppModel
    @Binding var appearance:Int
    private var modes:[String] { [m.tr("跟随系统","System"),m.tr("浅色","Light"),m.tr("深色","Dark")] }
    var body:some View {
        VStack(spacing:0) {
            PageTitle(title:m.tr("偏好设置","Settings"),count:nil) {
                Label(m.tr("自动保存","Auto-save"),systemImage:"checkmark.circle").font(.callout).foregroundStyle(Hue.muted)
            }
            Divider()
            ScrollView {
                VStack(alignment:.leading,spacing:compact ? 13 : 20) {
                    Text(m.tr("外观","Appearance")).font(.headline)
                    HStack(spacing:16) {
                        ForEach(modes.indices,id:\.self) { i in
                            Button { appearance = i } label: {
                                VStack(spacing:10) {
                                    MiniWindow(mode:i).frame(height:compact ? 86 : 108)
                                        .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(appearance == i ? Hue.blue : Hue.line,lineWidth:appearance == i ? 2 : 1))
                                    HStack(spacing:6) {
                                        Image(systemName:appearance == i ? "checkmark.circle.fill" : "circle").foregroundStyle(appearance == i ? Hue.blue : Hue.muted)
                                        Text(modes[i]).fontWeight(appearance == i ? .semibold : .regular)
                                    }
                                }.contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityAddTraits(appearance == i ? .isSelected : [])
                        }
                    }
                    Divider()
                    HStack(spacing:12) {
                        Image(systemName:"globe").font(.system(size:17,weight:.medium)).foregroundStyle(Hue.blue).frame(width:38,height:38).background(Hue.wash,in:RoundedRectangle(cornerRadius:10))
                        Text(m.tr("界面语言","Language")).fontWeight(.medium)
                        Spacer()
                        Picker(m.tr("语言","Language"),selection:Binding(get:{m.language},set:{m.setLanguage($0)})) {
                            Text("简体中文").tag(AppLanguage.zh)
                            Text("English").tag(AppLanguage.en)
                        }.labelsHidden().pickerStyle(.segmented).frame(width:218)
                    }
                    Divider()
                    HStack(spacing:14) {
                        PackageMark(size:44)
                        VStack(alignment:.leading,spacing:5) {
                            Text("IPA Dispatch").font(.headline)
                            Text(m.tr("版本 ","Version ") + version).font(.callout).foregroundStyle(Hue.muted)
                        }
                        Spacer()
                        Button { m.go(.updates) } label: { Label(m.tr("应用更新中心","App updates"),systemImage:"arrow.triangle.2.circlepath") }
                            .buttonStyle(WorkspaceButton()).disabled(!m.canLeaveQueue)
                    }.padding(compact ? 10 : 16).background(Hue.soft,in:RoundedRectangle(cornerRadius:12))
                }.padding(.horizontal,24).padding(.vertical,compact ? 14 : 24)
            }
            PaneFoot(symbol:"desktopcomputer",text:m.tr("外观和语言设置仅保存在这台 Mac 上。","Appearance and language are saved on this Mac."))
        }
    }
    private var version:String {
        let info = Bundle.main.infoDictionary ?? [:]
        return (info["CFBundleShortVersionString"] as? String ?? "2.0.10") + " (" + (info["CFBundleVersion"] as? String ?? "210") + ")"
    }
}

private struct MiniWindow:View {
    @Environment(\.shortWorkspace) private var compact
    let mode:Int
    var body:some View {
        GeometryReader { g in
            ZStack(alignment:.trailing) {
                preview(dark:mode == 2)
                if mode == 0 {
                    preview(dark:true).mask(Rectangle().frame(width:g.size.width/2).frame(maxWidth:.infinity,alignment:.trailing))
                }
            }
        }.clipShape(RoundedRectangle(cornerRadius:12)).accessibilityHidden(true)
    }
    private func preview(dark:Bool)->some View {
        let line = Color(hex:dark ? 0x485466 : 0xd9e0ec)
        let blue = Color(hex:dark ? 0x70acff : 0x2672e8)
        return HStack(spacing:0) {
            VStack(alignment:.leading,spacing:7) {
                HStack(spacing:3) { ForEach([0xff6159,0xffbd44,0x29c940],id:\.self) { n in Circle().fill(Color(hex:UInt32(n))).frame(width:5,height:5) } }
                RoundedRectangle(cornerRadius:3).fill(blue.opacity(0.32)).frame(height:10)
                ForEach(0..<3,id:\.self) { _ in Capsule().fill(line).frame(height:4) }
                Spacer(minLength:0)
            }.padding(9).frame(width:57).background(Color(hex:dark ? 0x191c21 : 0xeaf0f9))
            VStack(spacing:compact ? 4 : 9) {
                HStack {
                    Capsule().fill(Color(hex:dark ? 0xe5eaf3 : 0x51617a)).frame(width:39,height:6)
                    Spacer(minLength:2)
                    RoundedRectangle(cornerRadius:3).fill(blue).frame(width:26,height:10)
                }
                ForEach(0..<3,id:\.self) { i in
                    HStack(spacing:7) {
                        RoundedRectangle(cornerRadius:4).fill(blue.opacity(0.8-Double(i)*0.2)).frame(width:13,height:13)
                        Capsule().fill(line).frame(height:4)
                    }
                }
            }.padding(12).frame(maxWidth:.infinity,maxHeight:.infinity).background(Color(hex:dark ? 0x272b32 : 0xffffff))
        }
    }
}


struct WorkspaceSearch: View {
    @Environment(\.shortWorkspace) private var compact
    let placeholder:String
    @Binding var query:String
    var body:some View {
        HStack {
                Image(systemName:"magnifyingglass").foregroundStyle(Hue.muted)
                TextField(placeholder,text:$query).textFieldStyle(.plain)
                if !query.isEmpty {
                    Button { query = "" } label:{ Image(systemName:"xmark.circle.fill").foregroundStyle(Hue.muted) }.buttonStyle(.plain)
                }
            }.padding(.horizontal,9).frame(width:218,height:compact ? 30 : 36).background(Hue.soft,in:RoundedRectangle(cornerRadius:9))
                .overlay(RoundedRectangle(cornerRadius:9).stroke(Hue.line))
    }
}

struct RemovalBar: View {
    @Environment(\.shortWorkspace) private var compact
    @EnvironmentObject var model: AppModel
    let title:String
    let name:String
    let action:String
    let cancel:()->Void
    let confirm:()->Void
    var body:some View {
        HStack(spacing:12) {
            Image(systemName:"trash").foregroundStyle(Theme.danger)
            VStack(alignment:.leading,spacing:4) {
                Text(title).fontWeight(.semibold)
                Text(name).foregroundStyle(Hue.muted).lineLimit(1).truncationMode(.middle).help(name)
            }
            Spacer()
            Button(model.t("cancel"),action:cancel).buttonStyle(WorkspaceButton()).keyboardShortcut(.cancelAction)
            Button(role:.destructive,action:confirm) {
                Text(action).foregroundStyle(Theme.danger)
            }.buttonStyle(WorkspaceButton())
        }.padding(.horizontal,24).frame(height:compact ? 52 : 72).background(Hue.soft)
    }
}
