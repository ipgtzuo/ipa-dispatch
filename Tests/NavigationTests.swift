import AppKit
import SwiftUI

@main struct NavigationTests {
    @MainActor static func main() {
        _ = NSApplication.shared
        let m = AppModel()
        let dark = CommandLine.arguments.contains("--dark")
        NSApp.appearance = NSAppearance(named:dark ? .darkAqua : .aqua)
        m.language = CommandLine.arguments.contains("--english") ? .en : .zh
        m.history = []
        if CommandLine.arguments.contains("--fixtures") {
            let d = DeviceRecord(udid:"DEMO",name:"iPhone 15 Pro",state:"disconnected",connected:false,lastSeen:Date())
            m.devices = [d,DeviceRecord(udid:"DEMO2",name:"iPad Pro",state:"disconnected",connected:false,lastSeen:Date())]
            m.selectedDeviceID = d.id
            m.certificates = ["个人开发证书","测试设备","旧版签名","开发团队"].enumerated().map { i,title in
                CertificateRecord(id:UUID(),displayName:title,profileName:"Demo",teamID:"STUDIO00\(i)",appID:"com.example.*",expires:Date().addingTimeInterval(Double([180,140,-35,15][i])*86400),provisionedDevices:[i==1 ? "OTHER" : d.id],allDevices:false,isBuiltIn:i==1,importedAt:Date())
            }
            m.selectedCertificateID = m.certificates.first?.id
            m.history = ["今天 18:42  iPhone 15 Pro\n安装 · 成功 2  失败 0\nPeak Journal · Waveform","今天 17:19  iPad Pro\n安装 · 成功 1  失败 1\nLayers · Paperplane","昨天 12:38  \n仅签名 · 成功 1  失败 0\nWaveform","昨天 09:32  iPhone 15 Pro\n安装 · 成功 1  失败 0  未执行 2\nLayers"]
            let rows = m.history.enumerated().map { TaskSummary(index:$0.offset,record:$0.element) }
            precondition(rows.filter(\.failed).count == 1 && rows.filter(\.stopped).count == 1)
            precondition(TaskSummary(index:5,record:"Sun\nInstall · 0 succeeded  12 failed\nDemo").failed)
            precondition(!TaskSummary(index:6,record:"Sun\nInstall · 2 succeeded  0 failed\nDemo").failed)
        }
        let item = IPAItem(url:URL(fileURLWithPath:"/tmp/Dispatch-Test.ipa"))
        m.items = [item] + (1...6).map { IPAItem(url:URL(fileURLWithPath:"/tmp/Demo-\($0).ipa")) }
        m.selectedItemIDs = [item.id]
        m.urlDraft = "https://example.org/demo.ipa"
        m.showURLDownload = true
        let large = CommandLine.arguments.contains("--large")
        let root = ContentView().environmentObject(m).frame(width:large ? 1180 : 954,height:large ? 756 : 630)
        let host = NSHostingView(rootView:root)
        let window = NSWindow(contentRect:NSRect(x:0,y:0,width:large ? 1180 : 954,height:large ? 756 : 630),styleMask:[.titled,.fullSizeContentView],backing:.buffered,defer:false)
        window.contentView = host
        func check(_ page:AppModel.Page, name:String?=nil) {
            precondition(m.page == page)
            RunLoop.current.run(until:Date().addingTimeInterval(0.08))
            host.layoutSubtreeIfNeeded()
            precondition(window.sheets.isEmpty)
            precondition(m.chosen.map(\.id) == [item.id] && m.urlDraft.hasSuffix("demo.ipa"))
            print("PASS",page,host.fittingSize)
            if let dir=CommandLine.arguments.dropFirst().first, let rep=host.bitmapImageRepForCachingDisplay(in:host.bounds) {
                host.cacheDisplay(in:host.bounds,to:rep)
                try? rep.representation(using:.png,properties:[:])?.write(to:URL(fileURLWithPath:dir).appendingPathComponent((name ?? String(describing:page)) + ".png"))
            }
        }
        check(.queue)
        m.openCertificateManager(); check(.certificates)
        m.openImportCertificate(); precondition(m.showImport); check(.certificates,name:"importCertificate"); m.showImport=false
        m.go(.queue)
        for page in [AppModel.Page.history,.settings] { m.go(page); check(page); m.go(page); check(page) }
        m.go(.updates); check(.updates)
        m.showAddSource=true; check(.updates,name:"addSource"); m.showAddSource=false
        m.go(.certificates); check(.certificates)
        m.go(.settings); check(.settings)
        m.go(.queue); check(.queue)
        m.railOverride = true; check(.queue,name:"collapsed"); m.railOverride=false; check(.queue,name:"expanded"); m.railOverride=nil
        m.toggleDetails(); check(.queue,name:"details"); m.toggleDetails()
        m.log = (1...18).map { LogEntry(text:"[12:34:56]  Demo task  ·  Step " + String($0),isError:$0 == 3) }
        m.showConsole = true; check(.queue,name:"console"); m.showConsole = false
        m.showPassword = true; check(.queue,name:"password"); m.go(.settings); precondition(m.page == .queue); m.showPassword = false
        m.isDownloadingURL = true; m.go(.updates); precondition(m.page == .queue)
        m.isDownloadingURL = false
        m.isInstalling = true; m.openImportCertificate(); precondition(m.page == .queue)
        print("PASS locked navigation")
    }
}
