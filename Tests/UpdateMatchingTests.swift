import Foundation

@main struct UpdateMatchingTests {
    @MainActor static func main() throws {
        let sparse = Data(#"{"result":{"apps":[{"bundleIdentifier":"a"},{"bundleIdentifier":"b","name":"B","version":"1.0"}]}}"#.utf8)
        let decoded = try UpdateCenterModel.decodeApps(sparse)
        precondition(decoded.count == 2 && decoded[0].version.isEmpty && decoded[1].version == "1.0")
        do {
            _ = try UpdateCenterModel.decodeApps(Data(#"{"error":{"code":1011}}"#.utf8))
            preconditionFailure("Unreachable device must not be accepted")
        } catch DeviceReadError.unreachable {}
        if let filename = CommandLine.arguments.dropFirst().first {
            let records = try UpdateCenterModel.decodeApps(Data(contentsOf:URL(fileURLWithPath:filename)))
            print("Device fixture:", records.count, "records,",records.filter { $0.version.isEmpty }.count,"without a version")
        }
        print("PASS: sparse metadata, device unavailable")
        let apps = ["A","B","C"].map { InstalledApp(bundleID:$0,name:$0,version:"1.2",bundleVersion:"10") }
        let base = URL(string:"https://example.org/apps/list.json")!
        let fixture = """
        {"name":"Fixture","apps":[
        {"name":"A","bundleIdentifier":"A","versions":[{"version":"1.10","downloadURL":"a.ipa"},{"version":"1.3","downloadURL":"old.ipa"}]},
        {"name":"B","bundleIdentifier":"B","versions":[{"version":"2.0","downloadURL":"https://example.org/b.ipa"}]},
        {"name":"C","bundleIdentifier":"C","versions":[{"version":"1.2.0","downloadURL":"c.ipa"}]},
        {"name":"D","bundleIdentifier":"D","versions":[{"version":"3","downloadURL":"d.ipa"}]}]}
        """
        let payload = try JSONDecoder().decode(AltStoreSourcePayload.self,from:Data(fixture.utf8))
        let found = UpdateCenterModel.candidates(payload,base:base,installed:apps,sourceName:"local")
        precondition(found.map(\.app.bundleID) == ["A","B"])
        precondition(found[0].latestVersion == "1.10")
        precondition(found[0].downloadURL?.absoluteString == "https://example.org/apps/a.ipa")
        let newer = AppUpdate(app:apps[0],latestVersion:"2.2",downloadURL:base,sourceName:"other",sourceKind:.gitHub,size:nil,notes:nil)
        for group in [found+[newer], [newer]+found] {
            let merged = UpdateCenterModel.merged(group)
            precondition(merged.count == 2 && merged[0].sourceName == "other")
        }
        print("PASS: multiple updates, current/uninstalled exclusion, numeric versions, relative URL, source deduplication in both orders")
    }
}
