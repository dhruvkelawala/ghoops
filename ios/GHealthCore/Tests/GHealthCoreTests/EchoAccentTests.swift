import Testing
@testable import GHealthCore

@Test(arguments: [(0x16132D as UInt32, 0x897AF4 as UInt32), (0x0F0E23, 0x837AF4), (0x0C1823, 0x7BBAF4)])
func echoAccentMatchesApprovedSwatches(average: UInt32, expected: UInt32) throws {
    let accent = try #require(EchoAccent.color(average: .init(hex: average)))
    let swatch = EchoAccent.RGB(hex: expected)
    func channel(_ value: Double) -> Int { Int((value * 255).rounded()) }
    #expect(abs(channel(accent.red) - channel(swatch.red)) <= 2)
    #expect(abs(channel(accent.green) - channel(swatch.green)) <= 2)
    #expect(abs(channel(accent.blue) - channel(swatch.blue)) <= 2)
}

@Test func echoAccentDropsGreyBelowTheSaturationCutoff() {
    #expect(EchoAccent.color(average: .init(hex: 0x212121)) == nil)
    #expect(EchoAccent.color(average: .init(hex: 0x202025)) == nil)
    #expect(EchoAccent.color(average: .init(hex: 0x202026)) != nil)
}
