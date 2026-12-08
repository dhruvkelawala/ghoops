public enum PairingCopy {
    public static let invalidCode = "This isn't a ghoops pairing code. Run ghoops pair on your host and scan the code it shows."
    public static let expiredCode = "This code has expired or was already used. Run ghoops pair on your host again."
    public static func declined(host: HostName) -> String { "\(host.subject) didn't pair this iPhone. Run ghoops pair on it to try again." }
    public static let scanHint = "Point the camera at the code ghoops pair shows in your terminal. ghoops reads it here, so the code never passes through another app."
    public static let addressHint = "ghoops contacts this address only after you tap PAIR WITH THIS ADDRESS. If you don't recognise the address, close this and run ghoops pair again."
    public static func compareCode(host: HostName) -> String { "\(host.subject) now shows a code. If it is the same as this one, type y there." }
    public static let verificationHint = "The code changes every time you pair. ghoops never asks you to type it on this iPhone."
    public static func unpairTitle(host: HostName) -> String { "Unpair from \(host.phrase)?" }
    public static let unpair = "Unpair"
    public static let unpairKeep = "Unpair, keep workouts"
    public static let unpairDelete = "Unpair, delete workouts"
    public static let unpairDuringOtherWorkout = "Finish the workout for your other ghoops host before you unpair."
    public static func backup(host: HostName) -> String { "Your scores stay on \(host.phrase) and this iPhone. Workouts that haven't reached it yet are part of this iPhone's backup." }

    public static func unpairMessage(workouts: Int, changes: Int, host: HostName) -> String {
        let mac = host.phrase
        var message = "This iPhone stops reading from \(mac) and deletes the scores saved on it. Nothing is deleted on \(mac)."
        if workouts == 1 { message += " \(workouts) workout hasn't reached \(mac) yet." }
        if workouts > 1 { message += " \(workouts) workouts haven't reached \(mac) yet." }
        return switchMessage(base: message, activities: 0, changes: changes, mac: mac)
    }

    public static func switchMessage(base: String, activities: Int, changes: Int, mac: String, ifDifferentMac: Bool = false) -> String {
        var sentences = [base]
        let prefix = ifDifferentMac ? "If this is a different ghoops host, " : ""
        if activities > 0 {
            let action = activities == 1 ? "activity stays" : "activities stay"
            sentences.append(prefix + "\(activities) unsent \(action) on this iPhone for \(mac).")
        }
        if changes > 0 {
            let subject = changes == 1 ? "change" : "changes"
            let verb = changes == 1 ? "is" : "are"
            sentences.append(prefix + "\(changes) unsent \(subject) to \(mac) \(verb) discarded.")
        }
        return sentences.joined(separator: " ")
    }
}
