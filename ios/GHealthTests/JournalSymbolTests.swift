import Testing
import UIKit
@testable import GHealth

@Suite struct JournalSymbolTests {
    @Test func cannabisUsesLeafAndEveryCatalogueSymbolResolves() {
        #expect(JournalSymbol.name(for: "cannabis") == "leaf")
        #expect(JournalSymbol.name(for: "unknown") == "circle")
        let keys = [
            "alcohol", "late_caffeine", "late_meal", "screen_in_bed", "stress",
            "sick", "travel", "sauna", "cold_exposure", "melatonin", "cannabis"
        ]
        for key in keys {
            let name = JournalSymbol.name(for: key)
            #expect(name != "circle", "Missing symbol mapping for \(key)")
            #expect(UIImage(systemName: name) != nil, "SF Symbol \(name) missing for \(key)")
        }
    }
}
