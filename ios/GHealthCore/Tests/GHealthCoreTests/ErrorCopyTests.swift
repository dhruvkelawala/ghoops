import Foundation
import Testing
@testable import GHealthCore

@Test func systemErrorsUseTheOperationSentence() {
    let errors: [Error] = [
        NSError(domain: NSCocoaErrorDomain, code: 257, userInfo: [NSLocalizedDescriptionKey: "SYSTEM FILE TEXT"]),
        DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "SYSTEM DECODING TEXT")),
        URLError(.badServerResponse),
    ]
    let contexts: [(ErrorCopy.Context, String)] = [
        (.pair, "ghoops couldn't save this pairing on this phone. Try pairing again."),
        (.testConnection, "ghoops couldn't check the connection to {host}. Try again."),
        (.unpair, "ghoops couldn't remove this pairing on this phone. Try unpairing again."),
        (.undoActivity, "ghoops couldn't undo this activity change on this phone. Close and open the activity to check it."),
        (.readHeartRate, "ghoops couldn't load heart rate from {host}. Close and open this sheet to try again."),
        (.saveActivity, "ghoops couldn't save this activity on this phone. Try again."),
        (.deleteActivity, "ghoops couldn't delete this activity on this phone. Try again."),
        (.saveSession, "ghoops couldn't save your running activity on this phone. It will try again."),
    ]
    for (context, sentence) in contexts {
        for error in errors { #expect(ErrorCopy.message(error, context: context) == hostCopy(sentence, .unknown)) }
        for host in copyHosts { #expect(ErrorCopy.message(errors[0], context: context, host: host) == hostCopy(sentence, host)) }
    }
    #expect(ErrorCopy.message(errors[1], context: .refresh) == "ghoops couldn't update your saved data on this phone. It will try again.")
    #expect(ErrorCopy.message(errors[1], context: .syncChanges) == "ghoops couldn't finish syncing your changes on this phone. It will try again.")
}

@Test func timeoutsAndFailedConnectionsHaveDifferentCopy() {
    for host in copyHosts {
        #expect(ErrorCopy.message(URLError(.timedOut), context: .refresh, host: host) == hostCopy("{Host} is taking too long to answer. ghoops will try again.", host))
        #expect(ErrorCopy.message(ClientError.timedOut, context: .readHeartRate, host: host) == hostCopy("{Host} is taking too long to answer. ghoops will try again.", host))
        for code: URLError.Code in [.cannotConnectToHost, .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .dnsLookupFailed, .internationalRoamingOff, .callIsActive, .dataNotAllowed] {
            #expect(ErrorCopy.message(URLError(code), context: .testConnection, host: host) == hostCopy("Can't reach {host} over Tailscale. Is Tailscale on?", host))
        }
        #expect(ErrorCopy.message(URLError(.secureConnectionFailed), context: .testConnection, host: host) == hostCopy("ghoops couldn't check the connection to {host}. Try again.", host))
    }
}

@Test func approvedErrorsKeepTheirCopyAndRecoverableErrorsStaySilent() {
    let clientErrors: [(ClientError, String)] = [
        (.unauthorized, "This phone is no longer paired with {host}. Run ghoops pair on it, then scan its code."),
        (.rateLimited(retryAfter: 5), "{Host} is getting too many requests. Try again in a minute."),
        (.storeUnavailable, "{Host} can't open its saved health data. Log in on it, then try again."),
        (.offline, "Can't reach {host} over Tailscale. Is Tailscale on?"),
        (.incompatibleVersion, "{Host} and this phone run different versions of ghoops. Update both to the same version."),
        (.rejected, "{Host} could not save this. Check the times and try again."),
        (.notFound, "This activity changed on {host}. Close and open it again."),
        (.conflict, "This activity is now part of another one. Close and open it again."),
        (.http(500), "{Host} ran into a problem. Try again in a moment."),
    ]
    for (error, sentence) in clientErrors {
        #expect(ErrorCopy.message(error, context: .refresh) == hostCopy(sentence, .unknown))
        #expect(error.errorDescription == hostCopy(sentence, .unknown))
        for host in copyHosts { #expect(ErrorCopy.message(error, context: .refresh, host: host) == hostCopy(sentence, host)) }
    }
    let pairingErrors: [(PairingError, String)] = [
        (.keychain(-1), "ghoops couldn't use the pairing saved on this phone. Run ghoops pair on {host}, then scan its code."),
        (.activityRunning, "Finish your activity before you pair with another ghoops host."),
        (.invalidCode, "This isn't a ghoops pairing code. Run ghoops pair on your host and scan the code it shows."),
        (.enrolmentExpired, "This code has expired or was already used. Run ghoops pair on your host again."),
        (.enrolmentDeclined, "{Host} didn't pair this iPhone. Run ghoops pair on it to try again."),
    ]
    for (error, sentence) in pairingErrors {
        for host in copyHosts { #expect(ErrorCopy.message(error, context: .pair, host: host) == hostCopy(sentence, host)) }
    }
    for (context, area): (ErrorCopy.Context, SavedDataError.Area) in [(.savedActivities, .activities), (.waitingChanges, .changes), (.refresh, .activities), (.syncChanges, .changes)] {
        let error = NSError(domain: NSCocoaErrorDomain, code: 257)
        #expect(ErrorCopy.message(error, context: context) == SavedDataError(area: area).errorDescription)
        #expect(ErrorCopy.message(error, context: context, protectedDataAvailable: false) == nil)
    }
    #expect(ErrorCopy.message(SavedDataError(area: .changes), context: .saveActivity) == "ghoops couldn't read your waiting changes on this phone. It will try again.")
    #expect(ErrorCopy.message(SavedDataError(area: .activities), context: .deleteActivity, protectedDataAvailable: false) == nil)
    #expect(ErrorCopy.message(CancellationError(), context: .refresh) == nil)
    #expect(ErrorCopy.message(URLError(.cancelled), context: .refresh) == nil)
}
