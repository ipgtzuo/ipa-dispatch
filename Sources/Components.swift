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
    @Environment(\.colorScheme) private var scheme
    let status: InstallStatus

    var body: some View {
        let p = Palette(scheme: scheme)
        let color: Color = {
            switch status {
            case .signed, .installed, .done: return p.verified
            case .installing, .running: return p.signal
            case .failed: return p.danger
            case .reading, .queued: return p.inkFaint
            }
        }()
        Text(model.t("stamp.\(status.rawValue)"))
            .font(.data(10.5, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .overlay(
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .stroke(color.opacity(0.82), lineWidth: 1)
            )
    }
}

struct AppTile: View {
    @Environment(\.colorScheme) private var scheme
    let initial: String
    let index: Int

    var body: some View {
        let p = Palette(scheme: scheme)
        let tint = index.isMultiple(of: 3) ? p.signal : (index.isMultiple(of: 2) ? p.verified : p.inkSoft)
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(p.paperDeep)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(p.line, lineWidth: 1)
                )
            Text(initial)
                .font(.display(17))
                .foregroundStyle(p.ink)
            Rectangle()
                .fill(tint)
                .frame(width: 4, height: 18)
                .offset(x: -17)
        }
        .frame(width: 42, height: 42)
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

struct ManifestRow: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    let item: IPAItem
    let index: Int
    @State private var logOpen = false
    @State private var hovering = false

    private var itemLogs: [LogEntry] { model.itemLogs[item.id] ?? [] }

    var body: some View {
        let p = Palette(scheme: scheme)
        let selected = model.selectedItemIDs.contains(item.id)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                Button {
                    model.toggleSelection(item.id)
                } label: {
                    Image(systemName: selected ? "checkmark.square.fill" : "square")
                        .font(.body(12.5, weight: .medium))
                        .foregroundStyle(selected ? p.signal : p.inkFaint)
                        .frame(width: 18, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(model.isInstalling)
                .help(model.t("select"))

                Text(String(format: "%02d", index + 1))
                    .font(.data(9.5))
                    .foregroundStyle(p.inkFaint)
                    .frame(width: 22, alignment: .leading)

                AppTile(initial: item.initial, index: index)

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name)
                        .font(.body(14, weight: .semibold))
                        .foregroundStyle(p.ink)
                        .lineLimit(1)
                    HStack(spacing: 8) {
                        Text(item.bundleID.isEmpty ? model.t("readingBundle") : item.bundleID)
                            .font(.data(9.5))
                            .foregroundStyle(p.inkSoft)
                            .lineLimit(1)
                        Text("·").foregroundStyle(p.inkFaint)
                        Text(item.version.isEmpty ? "—" : "v\(item.version)")
                            .font(.data(9.5))
                            .foregroundStyle(p.inkFaint)
                        Text("·").foregroundStyle(p.inkFaint)
                        Text(item.sizeLabel)
                            .font(.data(9.5))
                            .foregroundStyle(p.inkFaint)
                    }
                }

                Spacer(minLength: 12)

                if item.status == .reading || item.status == .running || item.status == .installing {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.72)
                }
                StatusStamp(status: item.status)

                if item.signedURL != nil {
                    Button {
                        model.installSigned(item)
                    } label: {
                        Image(systemName: "arrow.down.to.line")
                            .font(.body(11, weight: .semibold))
                            .foregroundStyle(model.selectedDevice?.connected == true ? (hovering ? p.ink : p.inkSoft) : p.inkFaint)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(model.isInstalling || !(model.selectedDevice?.connected ?? false))
                    .help(model.t("install"))
                }

                if item.signedURL != nil || !itemLogs.isEmpty {
                    Menu {
                        if item.signedURL != nil {
                            Button {
                                model.beginRename(item)
                            } label: {
                                Label(model.t("edit.name"), systemImage: "pencil")
                            }
                        }
                        if !itemLogs.isEmpty {
                            Button {
                                withAnimation(.easeInOut(duration: 0.15)) { logOpen.toggle() }
                            } label: {
                                Label("\(model.t("log")) \(itemLogs.count)", systemImage: logOpen ? "chevron.up" : "terminal")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.body(11, weight: .semibold))
                            .foregroundStyle(hovering ? p.ink : p.inkSoft)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .disabled(model.isInstalling)
                }
                if !model.isInstalling {
                    Button {
                        model.remove(item)
                    } label: {
                        Image(systemName: "trash")
                            .font(.body(11, weight: .semibold))
                            .foregroundStyle(hovering ? p.danger : p.inkFaint)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(model.t("remove"))
                }
            }
            .padding(.vertical, 14)

            if let message = item.message {
                HStack(spacing: 6) {
                    Image(systemName: item.status == .failed ? "exclamationmark.triangle" : "arrow.triangle.branch")
                        .font(.body(9.5, weight: .semibold))
                    Text(message)
                        .font(.body(10.5))
                        .lineLimit(2)
                }
                .foregroundStyle(item.status == .failed ? p.danger : p.inkSoft)
                .padding(.leading, 77)
                .padding(.bottom, 10)
            }

            if logOpen && !itemLogs.isEmpty {
                InlineLogView(entries: itemLogs)
                    .padding(.leading, 77)
                    .padding(.trailing, 2)
                    .padding(.bottom, 10)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .onChange(of: item.status) { _, new in
            if new == .failed { logOpen = true }
        }
        .padding(.horizontal, 2)
        .contentShape(Rectangle())
        .simultaneousGesture(
            TapGesture().onEnded {
                guard !model.isInstalling else { return }
                model.toggleSelection(item.id)
            }
        )
        .onHover { hovering = $0 }
        .background(
            hovering
                ? p.paperRaised
                : ((item.status == .running || item.status == .installing)
                    ? p.signalSoft
                    : (item.status == .failed ? p.danger.opacity(0.04) : Color.clear))
        )
        .overlay(alignment: .bottom) {
            Rectangle().fill(p.line.opacity(0.55)).frame(height: 1)
        }
    }
}

struct RenameItemSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    let item: IPAItem
    @State private var name: String

    init(item: IPAItem) {
        self.item = item
        _name = State(initialValue: item.name)
    }

    var body: some View {
        let p = Palette(scheme: scheme)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(model.t("edit.name"))
                    .font(.display(28))
                    .foregroundStyle(p.ink)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.body(11, weight: .semibold))
                        .foregroundStyle(p.inkSoft)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 20)
            Text(model.t("name"))
                .font(.body(10.5, weight: .medium))
                .foregroundStyle(p.inkSoft)
                .padding(.bottom, 6)
            TextField("", text: $name)
                .textFieldStyle(.plain)
                .font(.body(13))
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 11).fill(p.paperRaised).overlay(RoundedRectangle(cornerRadius: 11).stroke(p.line)))
            HStack {
                Spacer()
                Button(model.t("cancel")) { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
                Button(model.t("save")) {
                    model.renameItem(id: item.id, name: name)
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.top, 24)
        }
        .padding(24)
        .frame(width: 420)
        .background(p.paper)
    }
}

struct AddRow: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let p = Palette(scheme: scheme)
        HStack(spacing: 8) {
            Button {
                model.chooseFiles()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                        .font(.body(10.5, weight: .semibold))
                    Text(model.t("addMore"))
                        .font(.body(11.5, weight: .medium))
                }
            }
            .buttonStyle(.plain)
            .disabled(model.isInstalling)
            Spacer()
            Button {
                model.showURLDownload = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "link")
                    Text(model.t("url.import"))
                }
                .font(.body(10.5))
                .foregroundStyle(p.inkSoft)
            }
            .buttonStyle(.plain)
            .disabled(model.isInstalling)
            Text(model.t("dropHint"))
                .font(.body(10.5))
                .foregroundStyle(p.inkFaint)
        }
        .foregroundStyle(p.inkSoft)
        .padding(.vertical, 14)
        .padding(.horizontal, 4)
        .background(
            Rectangle()
                .fill(Color.clear)
                .contentShape(Rectangle())
                .onTapGesture {
                    guard !model.isInstalling else { return }
                    model.chooseFiles()
                }
        )
    }
}

private struct DropActionButtonStyle: ButtonStyle {
    let primary: Bool
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let p = Palette(scheme: scheme)
        configuration.label
            .font(.body(12.5, weight: .semibold))
            .foregroundStyle(primary ? p.chalkOnSignal : p.ink)
            .frame(width: 236, height: 24)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(primary ? p.signal : Color.clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(primary ? Color.clear : p.line, lineWidth: 1)
                    )
            )
            .opacity(configuration.isPressed ? 0.78 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct DropZone: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let p = Palette(scheme: scheme)
        VStack(spacing: 16) {
            Spacer(minLength: 4)
            PackageGlyph()
            VStack(spacing: 8) {
                Text(model.t("drop.title"))
                    .font(.display(22))
                    .foregroundStyle(p.ink)
                Text(model.t("drop.subtitle"))
                    .font(.body(12.5))
                    .foregroundStyle(p.inkSoft)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 380)
            }
            Button {
                model.chooseFiles()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "folder")
                    Text(model.t("choose"))
                }
            }
            .buttonStyle(DropActionButtonStyle(primary: true))
            Button {
                model.showURLDownload = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "link")
                    Text(model.t("url.import"))
                }
            }
            .buttonStyle(DropActionButtonStyle(primary: false))
            Text(model.t("drop.formats"))
                .font(.data(9.5))
                .foregroundStyle(p.inkFaint)
                .padding(.top, 2)
            Spacer(minLength: 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            Button(action: model.chooseFiles) {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(model.isDropTargeted ? p.signalSoft : p.paperRaised)
                    .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.t("choose"))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(p.line, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(model.isDropTargeted ? p.signal : Color.clear, lineWidth: 1.5)
        )
        .animation(.easeOut(duration: 0.18), value: model.isDropTargeted)
    }
}

struct PackageGlyph: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let p = Palette(scheme: scheme)
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(p.paper)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(p.line, lineWidth: 1)
                )
                .frame(width: 56, height: 68)
                .rotationEffect(.degrees(-7))
            VStack(spacing: 0) {
                Rectangle().fill(p.signal).frame(width: 56, height: 10)
                Spacer()
                Image(systemName: "arrow.down.to.line")
                    .font(.body(16, weight: .semibold))
                    .foregroundStyle(p.ink)
                Spacer()
            }
            .frame(width: 56, height: 68)
            .rotationEffect(.degrees(-7))
        }
        .frame(width: 82, height: 82)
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
                    model.showLog = false
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.body(10.5, weight: .semibold))
                        .foregroundStyle(p.consoleText.opacity(0.55))
                        .frame(width: 24, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(model.t("log.resize"))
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
                            if dragStart == nil { dragStart = height }
                            let start = dragStart ?? height
                            height = min(440, max(150, start - value.translation.height))
                        }
                        .onEnded { _ in dragStart = nil }
                )
                .help(model.t("log.resize"))
        }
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

struct URLImportSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var url = ""
    private var p: Palette { Palette(scheme: scheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                AppLogoMark(size: 24)
                Spacer()
                Button {
                    if model.isDownloadingURL { model.cancelURLDownload() }
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.body(11, weight: .semibold))
                        .foregroundStyle(p.inkSoft)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 24)

            Text(model.t("url.title"))
                .font(.display(28))
                .foregroundStyle(p.ink)
            Text(model.t("url.desc"))
                .font(.body(11.5))
                .foregroundStyle(p.inkSoft)
                .lineSpacing(2)
                .padding(.top, 8)
                .padding(.bottom, 20)

            TextField("https://example.com/app.ipa", text: $url)
                .textFieldStyle(.plain)
                .font(.body(13))
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(p.paperRaised)
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(p.line, lineWidth: 1)
                        )
                )
                .disabled(model.isDownloadingURL)

            if let error = model.urlDownloadError {
                Text(error)
                    .font(.body(11.5))
                    .foregroundStyle(p.danger)
                    .padding(.top, 8)
            }

            if model.isDownloadingURL {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(model.urlDownloadFileName.isEmpty ? model.t("url.downloading") : model.urlDownloadFileName)
                            .font(.body(10.5, weight: .medium))
                            .foregroundStyle(p.ink)
                            .lineLimit(1)
                        Spacer()
                        Text(model.urlDownloadTotal > 0 ? "\(Int(model.urlDownloadProgress * 100))%" : "…")
                            .font(.data(10.5, weight: .semibold))
                            .foregroundStyle(p.inkSoft)
                            .monospacedDigit()
                    }
                    if model.urlDownloadTotal > 0 {
                        ProgressView(value: model.urlDownloadProgress)
                            .progressViewStyle(.linear)
                            .tint(p.signal)
                    } else {
                        ProgressView().controlSize(.small)
                    }
                    HStack(spacing: 8) {
                        Text(bytes(model.urlDownloadReceived)
                             + (model.urlDownloadTotal > 0 ? " / " + bytes(model.urlDownloadTotal) : ""))
                            .font(.data(9.5))
                            .foregroundStyle(p.inkSoft)
                        if model.urlDownloadSpeed > 0 {
                            Text("· " + bytes(Int64(model.urlDownloadSpeed)) + "/s")
                                .font(.data(9.5))
                                .foregroundStyle(p.inkFaint)
                        }
                        Spacer()
                        Button(model.t("url.cancelDownload")) {
                            model.cancelURLDownload()
                            dismiss()
                        }
                        .buttonStyle(SecondaryButtonStyle())
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(p.paperRaised)
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(p.line, lineWidth: 1))
                )
                .padding(.top, 12)
            }

            if !model.isDownloadingURL {
                HStack {
                    Spacer()
                    Button(model.t("cancel")) { dismiss() }
                        .buttonStyle(SecondaryButtonStyle())
                    Button(model.t("url.download")) { model.startURLDownload(url) }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.top, 24)
            }
        }
        .padding(24)
        .frame(width: 520)
        .background(p.paper)
        .onDisappear {
            if model.isDownloadingURL { model.cancelURLDownload() }
        }
        .onChange(of: model.isDownloadingURL) { _, downloading in
            if !downloading && model.urlDownloadError == nil && !model.showURLDownload {
                dismiss()
            }
        }
    }

    private func bytes(_ value: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: max(0, value), countStyle: .file)
    }
}

struct PasswordSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var password = ""
    @State private var error = ""

    var body: some View {
        let p = Palette(scheme: scheme)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                AppLogoMark(size: 24)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.body(11, weight: .semibold))
                        .foregroundStyle(p.inkSoft)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 24)

            Text(model.t("unlock.title"))
                .font(.display(28))
                .foregroundStyle(p.ink)
            Text(model.t("unlock.desc"))
                .font(.body(11.5))
                .foregroundStyle(p.inkSoft)
                .lineSpacing(2)
                .padding(.top, 8)
                .padding(.bottom, 20)

            VStack(alignment: .leading, spacing: 8) {
                Text(model.t("password.label"))
                    .font(.body(10.5, weight: .medium))
                    .foregroundStyle(p.inkSoft)
                SecureField(model.t("password.placeholder"), text: $password)
                    .textFieldStyle(.plain)
                    .font(.body(14))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(p.paperRaised)
                            .overlay(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .stroke(p.line, lineWidth: 1)
                            )
                    )
                    .onSubmit(submit)
            }

            if !error.isEmpty {
                Text(error)
                    .font(.body(11.5))
                    .foregroundStyle(p.danger)
                    .padding(.top, 8)
            }

            HStack {
                Spacer()
                Button(model.t("cancel")) { dismiss() }
                    .buttonStyle(SecondaryButtonStyle())
                Button(model.t(model.passwordPurpose == .signOnly ? "sign.only" : "install")) { submit() }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .padding(.top, 24)
        }
        .padding(24)
        .frame(width: 440)
        .background(p.paper)
        .interactiveDismissDisabled(model.isInstalling)
    }

    private func submit() {
        if password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            error = model.t("error.password")
            return
        }
        dismiss()
        model.submitPassword(password)
    }
}
