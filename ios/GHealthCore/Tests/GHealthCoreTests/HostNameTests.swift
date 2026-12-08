import Foundation
import Testing
@testable import GHealthCore

private func status(hostName: Any?) throws -> Status {
    let data = try Data(contentsOf: fixtureRoot.appendingPathComponent("status_full.json"))
    var body = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    var server = try #require(body["server"] as? [String: Any])
    server["host_name"] = hostName
    body["server"] = server
    return try JSONCoding.decoder().decode(Status.self, from: JSONSerialization.data(withJSONObject: body))
}

@Test func statusDecodesHostNameWhenPresent() throws {
    #expect(try fixture("status_full.json", as: Status.self).server.hostName == "Studio")
    #expect(try status(hostName: nil).server.hostName == nil)
    #expect(try status(hostName: NSNull()).server.hostName == nil)
}

@Test func snapshotNameWinsOverPairingName() throws {
    let named = try status(hostName: "Studio")
    #expect(HostName.current(status: named, pairingName: "Studio B").name == "Studio")
    #expect(HostName.current(status: try status(hostName: nil), pairingName: "Studio B").name == "Studio B")
    #expect(HostName.current(status: nil, pairingName: "Studio B").name == "Studio B")
    #expect(HostName.current(status: nil, pairingName: nil) == .unknown)
}

@Test func pairingNamesThatNameNothingAreUnknown() throws {
    #expect(HostName.pairing("Mac") == .unknown)
    #expect(HostName.pairing("") == .unknown)
    #expect(HostName.pairing("  ") == .unknown)
    #expect(HostName.current(status: try status(hostName: nil), pairingName: "Mac") == .unknown)
    #expect(HostName.pairing("Studio").name == "Studio")
}

@Test func hostNameReadsInSentences() {
    let studio = HostName("  Studio  ")
    #expect(studio.name == "Studio")
    #expect((studio.phrase, studio.subject) == ("Studio", "Studio"))
    #expect(HostName("").name == nil)
    #expect((HostName.unknown.phrase, HostName.unknown.subject) == ("your ghoops host", "Your ghoops host"))
}

@Test func olderLiveContentDecodesWithoutHostName() throws {
    let older = Data(#"{"bpm":158,"zone":4,"strainEstimate":6.4,"avgHR":146,"pausedTotal":0,"isPaused":false,"hrState":"live"}"#.utf8)
    #expect(try JSONDecoder().decode(ActivityContentState.self, from: older).hostName == nil)
    var state = try JSONDecoder().decode(ActivityContentState.self, from: older)
    state.hostName = "Studio"
    #expect(try JSONDecoder().decode(ActivityContentState.self, from: JSONEncoder().encode(state)).hostName == "Studio")
}

/// The two hosts each copy test checks: a named one and none known (host-name-spec §6.3).
let copyHosts = [HostName("Studio"), HostName.unknown]

/// Fills `{host}` with the mid-sentence form and `{Host}` with the sentence-start form.
func hostCopy(_ template: String, _ host: HostName) -> String {
    template.replacingOccurrences(of: "{host}", with: host.phrase).replacingOccurrences(of: "{Host}", with: host.subject)
}

@Test func hostCopyFillsBothForms() {
    #expect(hostCopy("{Host} could not save this. Saved on {host}.", HostName("Studio")) == "Studio could not save this. Saved on Studio.")
    #expect(hostCopy("{Host} could not save this. Saved on {host}.", .unknown) == "Your ghoops host could not save this. Saved on your ghoops host.")
}

@Test func endedNoteNamesTheHost() throws {
    let older = Data(#"{"bpm":158,"zone":4,"strainEstimate":7.9,"avgHR":146,"pausedTotal":0,"isPaused":false,"hrState":"live","endedAt":0}"#.utf8)
    var state = try JSONDecoder().decode(ActivityContentState.self, from: older)
    #expect(state.endedNote == "Saved on your phone. Band Strain comes from your ghoops host.")
    state.hostName = "Studio"
    #expect(state.endedNote == "Saved on your phone. Band Strain comes from Studio.")
    state.strainEstimate = nil
    #expect(state.endedNote == "Saved on your phone. Strain needs Studio.")
}
