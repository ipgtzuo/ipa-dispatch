import Foundation

@main struct QueueV2Tests {
    @MainActor static func main() async {
        let m = AppModel()
        let d = DeviceRecord(udid:"demo",name:"Test",state:"available",connected:true,lastSeen:Date())
        let c = CertificateRecord(id:UUID(),displayName:"Fixture",profileName:"Test",teamID:"Test",appID:"*",expires:Date().addingTimeInterval(3600),provisionedDevices:[d.id],allDevices:false,isBuiltIn:false,importedAt:Date())
        m.devices = [d]; m.selectedDeviceID = d.id
        m.certificates = [c]; m.selectedCertificateID = c.id
        precondition(!m.canSignOnly && !m.canInstall && m.reason(install:false) != m.t("error.profile"))
        let urls = (1...3).map { URL(fileURLWithPath:"/tmp/dispatch-test-\($0).ipa") }
        m.items = urls.map { IPAItem(url:$0) }
        for i in 1...2 {
            m.items[i].status = .queued
            m.items[i].bundleID = "test.\(i)"
            m.items[i].size = Int64(i*1024*1024)
        }
        m.selectedItemIDs = Set(m.items.dropFirst().map(\.id))
        precondition(m.chosen.map(\.url) == Array(urls.dropFirst()) && m.canInstall && m.totalSize == 3145728)
        m.toggleSelection(m.items[0].id)
        precondition(!m.canSignOnly && !m.canInstall)
        m.toggleSelection(m.items[0].id)
        m.devices[0].connected = false
        precondition(m.canSignOnly && !m.canInstall)
        m.devices[0].connected = true
        m.isInstalling = true
        m.clear(); m.toggleSelection(m.items[1].id)
        precondition(m.chosen.count == 2 && !m.canInstall)
        m.isInstalling = false
        m.retryIDs = [m.items[2].id]
        m.job = .install
        m.retryFailed()
        precondition(m.showPassword && m.chosen.map(\.url) == [urls[2]])
        m.clear()
        precondition(m.chosen.isEmpty && !m.retryAvailable)
        print("Queue validation passed")
    }
}
