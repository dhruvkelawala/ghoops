import GHealthCore
import Testing

@Test func unpairCountsUnsentWork() {
    let studio = HostName("Studio")
    let base = "This iPhone stops reading from Studio and deletes the scores saved on it. Nothing is deleted on Studio."
    #expect(PairingCopy.unpairMessage(workouts: 0, changes: 0, host: studio) == base)
    #expect(PairingCopy.unpairMessage(workouts: 1, changes: 1, host: studio)
            == base + " 1 workout hasn't reached Studio yet. 1 unsent change to Studio is discarded.")
    #expect(PairingCopy.unpairMessage(workouts: 2, changes: 2, host: studio)
            == base + " 2 workouts haven't reached Studio yet. 2 unsent changes to Studio are discarded.")
    #expect(PairingCopy.unpairMessage(workouts: 0, changes: 0, host: .unknown)
            == "This iPhone stops reading from your ghoops host and deletes the scores saved on it. Nothing is deleted on your ghoops host.")
}

@Test func replaceQualifiesEachUnsentCount() {
    #expect(PairingCopy.switchMessage(base: "Replace.", activities: 0, changes: 0, mac: "Studio", ifDifferentMac: true) == "Replace.")
    #expect(PairingCopy.switchMessage(base: "Replace.", activities: 1, changes: 0, mac: "Studio", ifDifferentMac: true)
            == "Replace. If this is a different ghoops host, 1 unsent activity stays on this iPhone for Studio.")
    #expect(PairingCopy.switchMessage(base: "Replace.", activities: 0, changes: 1, mac: "Studio", ifDifferentMac: true)
            == "Replace. If this is a different ghoops host, 1 unsent change to Studio is discarded.")
    #expect(PairingCopy.switchMessage(base: "Replace.", activities: 2, changes: 2, mac: "Studio", ifDifferentMac: true)
            == "Replace. If this is a different ghoops host, 2 unsent activities stay on this iPhone for Studio. If this is a different ghoops host, 2 unsent changes to Studio are discarded.")
}

@Test func pairingCopyNamesTheHostOrSaysYourHost() {
    for host in copyHosts {
        #expect(PairingCopy.declined(host: host) == hostCopy("{Host} didn't pair this iPhone. Run ghoops pair on it to try again.", host))
        #expect(PairingCopy.compareCode(host: host) == hostCopy("{Host} now shows a code. If it is the same as this one, type y there.", host))
        #expect(PairingCopy.unpairTitle(host: host) == hostCopy("Unpair from {host}?", host))
        #expect(PairingCopy.backup(host: host) == hostCopy("Your scores stay on {host} and this iPhone. Workouts that haven't reached it yet are part of this iPhone's backup.", host))
    }
    #expect(PairingCopy.invalidCode == "This isn't a ghoops pairing code. Run ghoops pair on your host and scan the code it shows.")
    #expect(PairingCopy.expiredCode == "This code has expired or was already used. Run ghoops pair on your host again.")
    #expect(PairingCopy.scanHint.hasPrefix("Point the camera at the code ghoops pair shows in your terminal."))
    #expect(PairingCopy.addressHint.hasPrefix("ghoops contacts this address only after you tap PAIR WITH THIS ADDRESS."))
    #expect(PairingCopy.unpairDuringOtherWorkout == "Finish the workout for your other ghoops host before you unpair.")
}

@Test func weekFootnoteNamesTheHost() {
    for host in copyHosts {
        #expect(WeekText.footnote(host: host) == hostCopy("Weeks run Monday to Sunday. Set the targets on {host} with ghoops config set.", host))
    }
}
