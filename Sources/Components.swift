import SwiftUI
import AppKit

/// 窗口右上角的真实应用图标。build.sh 会把 Resources/AppIcon.icns 复制进
/// AppName.app/Contents/Resources/；源码直接运行或资源缺失时回退到矢量 BrandMark。
/// 刻意做成「无框水印」：它是纯展示，不该和左边两个可点击的带框按钮长得一样。
struct AppLogoMark: View {
    @Environment(\.colorScheme) private var scheme
    var size: CGFloat = 34
    private var p: Palette { Palette(scheme: scheme) }

    private static let icon: NSImage? = {
        guard let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns") else {
            return nil
        }
        return NSImage(contentsOf: url)
    }()

    var body: some View {
        Group {
            if let icon = Self.icon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.29, style: .continuous))
                    // 只留一圈几乎看不见的边界，避免深色图标糊进深色顶栏；不加阴影。
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                            .strokeBorder(p.line.opacity(0.55), lineWidth: 0.5)
                    )
            } else {
                BrandMark(size: size)
            }
        }
        .accessibilityLabel("IPA Dispatch")
    }
}

struct BrandMark: View {
    @Environment(\.colorScheme) private var scheme
    /// 与 `AppLogoMark` 同档：同一 size 下 icns 与矢量回退必须一样大（spec §4）。
    var size: CGFloat = 24
    var body: some View {
        let p = Palette(scheme: scheme)
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                .fill(p.signal)                       // accent.mark（纯图形）
            Image(systemName: "arrow.down.to.line")
                .font(.body(13, weight: .bold))
                .foregroundStyle(p.chalkOnSignal)     // text.onAccent
        }
        .frame(width: size, height: size)
        // 不做阴影：Logo 是展示件，加阴影会与可点按钮混淆（spec §4）。
    }
}

struct StatusChip: View {
    @Environment(\.colorScheme) private var scheme
    let icon: String
    let title: String
    let detail: String
    let active: Bool

    var body: some View {
        let p = Palette(scheme: scheme)
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.body(11, weight: .medium))
                .foregroundStyle(active ? p.verified : p.inkFaint)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.body(11.5, weight: .medium))
                    .foregroundStyle(p.ink)
                    .lineLimit(1)
                Text(detail)
                    .font(.data(8.5))
                    .foregroundStyle(active ? p.verified : p.inkFaint)
                    .lineLimit(1)
            }
            Image(systemName: "chevron.down")
                .font(.body(8.5, weight: .semibold))
                .foregroundStyle(p.inkFaint)
                .padding(.leading, 1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(p.paperRaised)
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(p.line, lineWidth: 1)
                )
        )
        .help(detail)
    }
}

struct StatusStamp: View {
    @EnvironmentObject private var model: AppModel
    let status: InstallStatus
    var body: some View {
        let color: Color = {
            switch status {
            case .signed, .installed, .done: return Hue.green
            case .installing, .running: return Hue.blue
            case .failed: return Theme.danger
            case .reading, .queued: return Hue.muted
            }
        }()
        let symbol = status == .failed ? "exclamationmark.circle" :
            (status == .queued ? "clock" : (status == .running || status == .reading || status == .installing ? "arrow.triangle.2.circlepath" : "checkmark.circle"))
        StateTag(text:model.t("stamp.\(status.rawValue)"),color:color,icon:symbol)
    }
}

struct AppTile: View {
    let initial: String
    var body: some View {
        Text(initial).font(.system(size:17,weight:.semibold)).foregroundStyle(Hue.blue)
            .frame(width:38,height:38).background(Hue.wash,in:RoundedRectangle(cornerRadius:10))
    }
}

struct InlineLogView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    let entries: [LogEntry]
    @State private var copied = false
    private var p: Palette { Palette(scheme: scheme) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Circle().fill(p.signal).frame(width: 5, height: 5)
                Text(model.t("runLog"))
                    .font(.data(9.5, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(p.consoleText)
                Text(model.t("lines", String(entries.count)))
                    .font(.data(8.5))
                    .foregroundStyle(p.consoleText.opacity(0.55))
                Spacer()
                Button {
                    let text = entries.map(\.text).joined(separator: "\n")
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { copied = false }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        Text(model.t(copied ? "copied" : "copy"))
                    }
                    .font(.data(8.5))
                    .foregroundStyle(copied ? p.verified : p.consoleText.opacity(0.55))
                }
                .buttonStyle(.plain)
                .help(model.t("copy"))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(entries) { entry in
                            Text(entry.text)
                                .font(.data(9.5))
                                .lineSpacing(1.5)
                                .foregroundStyle(entry.isError ? p.consoleTextDanger : p.consoleText)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(entry.id)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8)
                }
                .frame(maxHeight: 170)
                .scrollIndicators(.visible)
                .onChange(of: entries.count) { _, _ in
                    guard let last = entries.last else { return }
                    withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
        .background(p.console)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(p.consoleText.opacity(0.1), lineWidth: 1)
        )
    }
}

struct RenameBar: View {
    @EnvironmentObject var model:AppModel
    let item:IPAItem
    @State private var name:String
    @FocusState private var focused:Bool
    init(item:IPAItem) { self.item = item; _name = State(initialValue:item.name) }
    private func save() {
        guard !name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { return }
        model.renameItem(id:item.id,name:name)
    }
    var body: some View {
        HStack {
            TextField(model.t("name"),text:$name).textFieldStyle(.roundedBorder).focused($focused)
                .onSubmit(save).onAppear { focused = true }
            Button(model.t("cancel")) { model.editingItem = nil }.keyboardShortcut(.cancelAction)
            Button(model.t("save"),action:save).disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
        }.padding(10).background(Hue.soft,in:RoundedRectangle(cornerRadius:9))
    }
}

struct ErrorBanner: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    let text: String
    var body: some View {
        let p = Palette(scheme: scheme)
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.body(11, weight: .semibold))
                .foregroundStyle(p.danger)
                .padding(.top, 2)
            Text(text)
                .font(.body(11.5))
                .foregroundStyle(p.danger)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button {
                model.error = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.body(9.5, weight: .semibold))
                    .foregroundStyle(p.danger.opacity(0.82))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minHeight: 36)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(p.danger.opacity(0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(p.danger.opacity(0.55), lineWidth: 1)
                )
        )
    }
}

/// 状态胶囊：带色点与浅底，不再做成旋转的「印章」，避免被误认成可点按钮。
/// 状态 + 签名方式合并成一枚胶囊。原先「本机签名」被 Spacer 顶到右栏底部，
/// 与「本次」卡片之间留一块空白、自己又孤零零一行，现在并入状态本身。
struct StampView: View {
    @Environment(\.colorScheme) private var scheme
    let label: String
    let color: Color
    let note: String

    var body: some View {
        let p = Palette(scheme: scheme)
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 5, height: 5)
            Text(label)
                .font(.data(10.5, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(color)
            Rectangle()
                .fill(p.line)
                .frame(width: 1, height: 11)
            Image(systemName: "lock.shield")
                .font(.body(9.5, weight: .medium))
            Text(note)
                .font(.body(9.5))
        }
        .foregroundStyle(p.inkSoft)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            Capsule().fill(color.opacity(0.1))
                .overlay(Capsule().stroke(color.opacity(0.35), lineWidth: 1))
        )
        .fixedSize()
        .help(note)
    }
}

struct ConsolePanel: View {
    @Environment(\.shortWorkspace) private var compact
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    @Binding var height: CGFloat
    @State private var dragStart: CGFloat?
    @State private var copied = false
    private var p: Palette { Palette(scheme: scheme) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Circle().fill(p.signal).frame(width: 6, height: 6)
                Text(model.t("runLog"))
                    .font(.data(9.5, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(p.consoleText)
                Text(model.t("lines", String(model.log.count)))
                    .font(.data(9.5))
                    .foregroundStyle(p.consoleText.opacity(0.55))
                Spacer()
                Button {
                    copyAll()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        Text(model.t(copied ? "copied" : "copy"))
                    }
                    .font(.data(9.5))
                    .foregroundStyle(copied ? p.verified : p.consoleText.opacity(0.82))
                    .frame(minHeight: 22)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(model.t("copy"))
                Button {
                    model.log.removeAll()
                } label: {
                    Text(model.t("clear"))
                        .font(.data(9.5))
                        .foregroundStyle(p.consoleText.opacity(0.55))
                        .frame(minHeight: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button {
                    model.showConsole = false
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.body(10.5, weight: .semibold))
                        .foregroundStyle(p.consoleText.opacity(0.55))
                        .frame(width: 24, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(model.t("close"))
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 6)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        ForEach(model.log) { entry in
                            Text(entry.text)
                                .font(.data(10.5))
                                .lineSpacing(1.5)
                                .foregroundStyle(entry.isError ? p.consoleTextDanger : p.consoleText)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(entry.id)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 10)
                }
                .onChange(of: model.log.count) { _, _ in
                    guard let last = model.log.last else { return }
                    withAnimation(.easeOut(duration: 0.12)) {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
        .frame(height: compact ? min(height,240) : height)
        .background(p.console)
        .overlay(alignment: .top) {
            Capsule()
                .fill(p.consoleText.opacity(0.22))
                .frame(width: 38, height: 3)
                .padding(.top, 4)
                .frame(maxWidth: .infinity)
                .frame(height: 14)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 1)
                        .onChanged { value in
                            if dragStart == nil { dragStart = compact ? min(height,240) : height }
                            let start = dragStart ?? height
                            height = min(compact ? 240 : 440, max(150, start - value.translation.height))
                        }
                        .onEnded { _ in dragStart = nil }
                )
                .help(model.t("log.resize"))
        }
        .clipShape(RoundedRectangle(cornerRadius:12,style:.continuous))
        .overlay {
            RoundedRectangle(cornerRadius:12,style:.continuous)
                .strokeBorder(Hue.line,lineWidth:1).allowsHitTesting(false)
        }
        .padding(.horizontal,24)
        .padding(.bottom,compact ? 9 : 16)
    }

    private func copyAll() {
        let text = model.log.map(\.text).joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
            copied = false
        }
    }
}

struct URLImportBar: View {
    @Environment(\.shortWorkspace) private var compact
    @EnvironmentObject var model: AppModel
    @FocusState private var focused:Bool
    private func submit() {
        if !model.isDownloadingURL && !model.urlDraft.isEmpty { model.startURLDownload(model.urlDraft) }
    }
    private func close() {
        model.cancelURLDownload()
        model.showURLDownload = false
    }
    var body: some View {
        VStack(alignment:.leading,spacing:7) {
            HStack(spacing:10) {
                Image(systemName:"link").foregroundStyle(Hue.muted)
                if model.isDownloadingURL {
                    Text(model.urlDownloadFileName).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Text(progressText).font(.caption).monospacedDigit()
                    Button(model.t("url.cancelDownload"),action:close)
                } else {
                    TextField("https://example.com/app.ipa",text:$model.urlDraft)
                        .textFieldStyle(.plain).focused($focused).onSubmit(submit).onAppear { focused = true }
                    Button(model.t("url.download"),action:submit).buttonStyle(WorkspaceButton(primary:true))
                        .disabled(model.urlDraft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    Button(action:close) { Image(systemName:"xmark") }.buttonStyle(.plain)
                }
            }
            if model.isDownloadingURL {
                if model.urlDownloadTotal > 0 { ProgressView(value:model.urlDownloadProgress) }
                else { ProgressView().controlSize(.small) }
            }
            if let error = model.urlDownloadError { Text(error).foregroundStyle(Theme.danger).font(.caption) }
        }.padding(compact ? 7 : 12).background(Hue.soft,in:RoundedRectangle(cornerRadius:10))
    }
    private var progressText: String {
        let received = ByteCountFormatter.string(fromByteCount:model.urlDownloadReceived,countStyle:.file)
        let total = model.urlDownloadTotal > 0 ? " / " + ByteCountFormatter.string(fromByteCount:model.urlDownloadTotal,countStyle:.file) : ""
        return received + total + " · " + ByteCountFormatter.string(fromByteCount:Int64(model.urlDownloadSpeed),countStyle:.file) + "/s"
    }
}

struct PasswordBar: View {
    @Environment(\.shortWorkspace) private var compact
    @EnvironmentObject private var model: AppModel
    @State private var password = ""
    @FocusState private var focused: Bool
    var body:some View {
        HStack(spacing:12) {
            Image(systemName:"lock").foregroundStyle(Hue.blue)
            VStack(alignment:.leading,spacing:4) {
                Text(model.t("unlock.title")).fontWeight(.semibold)
                Text(model.t("unlock.desc")).font(.system(size:12)).foregroundStyle(Hue.muted).fixedSize(horizontal:false,vertical:true)
            }
            Spacer()
            SecureField(model.t("password.placeholder"),text:$password)
                .textFieldStyle(.plain).padding(.horizontal,10).frame(width:190,height:36)
                .background(Hue.page,in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(focused ? Hue.blue : Hue.line))
                .focused($focused).onSubmit(submit)
            Button(model.t("cancel")) { model.showPassword=false }.buttonStyle(WorkspaceButton()).keyboardShortcut(.cancelAction)
            Button(model.t(model.passwordPurpose == .signOnly ? "sign.only" : "install"),action:submit)
                .buttonStyle(WorkspaceButton(primary:true)).disabled(empty)
        }.padding(.horizontal,24).padding(.vertical,compact ? 9 : 16).background(Hue.soft).onAppear { focused=true }
    }
    private var empty:Bool { password.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty }
    private func submit() {
        guard !empty,model.showPassword else { return }
        model.submitPassword(password)
    }
}
