#if DEBUG
import Foundation
import GHealthCore

extension AppModel {
    func configureJournalAPI() {
        guard fixtureEditAPI == nil, let snapshot = serverCached?.snapshot, snapshot.journal != nil else { return }
        let args = ProcessInfo.processInfo.arguments
        let argument = args.firstIndex(of: "-GHealthJournalFixture").flatMap { i in args.indices.contains(i + 1) ? args[i + 1] : nil }
        guard argument != nil || fixtureSet == .fresh || fixtureSet == .journalFirst || fixtureSet == .journalAll else { return }
        let mode: FixtureEditAPI.MutationMode = switch argument {
        case "waiting": .offline
        case "rollback": .reject(.rejected)
        default: .answer
        }
        fixtureEditAPI = FixtureEditAPI(mutationMode: mode, journalEditing: true, seedSnapshot: snapshot)
    }
}
#endif
