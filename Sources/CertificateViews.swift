import SwiftUI
import UniformTypeIdentifiers

struct ImportCertificatePane: View {
    @EnvironmentObject private var model: AppModel
    @State private var p12URL: URL?
    @State private var profileURL: URL?
    @State private var displayName = ""
    @State private var password = ""
    @State private var showP12Picker = false
    @State private var showProfilePicker = false
    @State private var localError = ""
    @State private var profileInfo: ProfileInfo?

    private var status:String {
        if model.isImportingCertificate { return model.t("cert.import.validating") }
        if let info = profileInfo {
            let devices = info.allDevices ? model.t("cert.allDevices") : model.t("cert.import.devices",String(info.devices.count))
            return info.name + " · " + devices + (canSubmit ? "" : " · " + importBlockedReason)
        }
        return canSubmit ? model.t("cert.import.desc") : importBlockedReason
    }

    var body: some View {
        InlinePanel {
            HStack(spacing:10) {
                fileRow(url:p12URL,choose:model.t("cert.import.chooseP12")) { showP12Picker=true }
                fileRow(url:profileURL,choose:model.t("cert.import.chooseProfile")) { showProfilePicker=true }
            }
            HStack(spacing:10) {
                TextField(model.t("cert.name"),text:$displayName)
                    .help(model.t("cert.namePlaceholder"))
                    .textFieldStyle(.plain).padding(.horizontal,10).frame(height:34).background(fieldBackground)
                SecureField(model.t("password.placeholder"),text:$password)
                    .textFieldStyle(.plain).padding(.horizontal,10).frame(height:34).background(fieldBackground)
                Button(action:submit) {
                    Label(model.t("cert.import.button"),systemImage:"square.and.arrow.down")
                }.buttonStyle(WorkspaceButton(primary:true)).disabled(!canSubmit || model.isImportingCertificate)
            }
            if let error = localError.isEmpty ? model.importError : localError {
                Text(error).font(.system(size:12)).foregroundStyle(Theme.danger).fixedSize(horizontal:false,vertical:true)
            } else {
                HStack(spacing:6) {
                    if model.isImportingCertificate { ProgressView().controlSize(.small) }
                    Text(status).lineLimit(1).truncationMode(.middle).help(status)
                }.font(.system(size:12)).foregroundStyle(Hue.muted)
            }
        }
        .help(model.t("cert.import.desc"))
        .fileImporter(isPresented: $showP12Picker, allowedContentTypes: [UTType(filenameExtension: "p12") ?? .data], allowsMultipleSelection: false) { result in
            if case let .success(urls) = result, let url = urls.first {
                _ = url.startAccessingSecurityScopedResource()
                p12URL = url
                model.importError = nil
                localError = ""
            }
        }
        .fileImporter(isPresented: $showProfilePicker, allowedContentTypes: [UTType(filenameExtension: "mobileprovision") ?? .data], allowsMultipleSelection: false) { result in
            if case let .success(urls) = result, let url = urls.first {
                _ = url.startAccessingSecurityScopedResource()
                profileURL = url
                model.importError = nil
                localError = ""
                profileInfo = try? CertificateStore.parseProfile(url)
            }
        }
    }

    private var canSubmit: Bool {
        p12URL != nil && profileURL != nil && !password.isEmpty
    }

    /// 第 10 条：把「为什么不能点」写成一句话，替代无解释的灰按钮
    private var importBlockedReason: String {
        if p12URL == nil { return model.t("cert.import.reason.p12") }
        if profileURL == nil { return model.t("cert.import.reason.profile") }
        if password.isEmpty { return model.t("cert.import.reason.password") }
        return ""
    }

    private var fieldBackground: some View {
        RoundedRectangle(cornerRadius: 11, style: .continuous)
            .fill(Hue.page)
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(Hue.line, lineWidth: 1)
            )
    }

    private func fileRow(url:URL?,choose:String,action:@escaping ()->Void)->some View {
        Button(action:action) {
            HStack(spacing:8) {
                Image(systemName:url == nil ? "folder" : "checkmark.circle").foregroundStyle(url == nil ? Hue.blue : Hue.green)
                Text(url?.lastPathComponent ?? choose).lineLimit(1).truncationMode(.middle)
                Spacer(minLength:0)
                Image(systemName:"ellipsis").foregroundStyle(Hue.muted)
            }.padding(.horizontal,10).frame(maxWidth:.infinity,minHeight:32).background(fieldBackground).contentShape(Rectangle())
        }.buttonStyle(.plain).help(url?.path ?? choose).accessibilityLabel(choose)
    }

    private func submit() {
        guard let p12URL, let profileURL else {
            localError = model.t("cert.import.required")
            return
        }
        guard !password.isEmpty else {
            localError = model.t("error.password")
            return
        }
        localError = ""
        Task {
            await model.importCertificate(p12: p12URL, profile: profileURL, name: displayName, password: password)
        }
    }
}
