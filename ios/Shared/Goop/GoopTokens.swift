import SwiftUI
import GHealthCore

enum Goop {
    enum Color {
        static let sleep = SwiftUI.Color(goopHex: 0x7BA1BB)
        static let recoveryHigh = SwiftUI.Color(goopHex: 0x19EC06)
        static let recoveryMedium = SwiftUI.Color(goopHex: 0xFFDF00)
        static let recoveryLow = SwiftUI.Color(goopHex: 0xFC0028)
        static let strain = SwiftUI.Color(goopHex: 0x0294E7)
        static let ringTrack = SwiftUI.Color(goopHex: 0x343C42)
        static let positive = SwiftUI.Color(goopHex: 0x00F19F)
        static let caution = SwiftUI.Color(goopHex: 0xFFA722)
        static let neutral = SwiftUI.Color(goopHex: 0x848586)
        static let sufficient = SwiftUI.Color(goopHex: 0xD6D9DB)
        static let healthOK = SwiftUI.Color(goopHex: 0x14E09E)
        static let dayHR = SwiftUI.Color(goopHex: 0x67AEE6)
        static let text1 = SwiftUI.Color(goopHex: 0xFFFFFF)
        static let text2 = SwiftUI.Color(goopHex: 0xA4A8AB)
        static let text3 = SwiftUI.Color(goopHex: 0x75777B)
        static let textSoft = SwiftUI.Color(goopHex: 0xC4C8CB)
        static let iconMuted = SwiftUI.Color(goopHex: 0x9AA0A5)
        static let monitorSub = SwiftUI.Color(goopHex: 0xD5D8DA)
        static let legendText = SwiftUI.Color(goopHex: 0xD8DADC)
        static let bodyText = SwiftUI.Color(goopHex: 0xE9ECEE)
        static let laneLabel = SwiftUI.Color(goopHex: 0xB4B9BD)
        static let tickLabel = SwiftUI.Color(goopHex: 0x8E959A)
        static let chevronDial = SwiftUI.Color(goopHex: 0x8A9096)
        static let avatar = SwiftUI.Color(goopHex: 0x6B757D)
        static let battery = SwiftUI.Color(goopHex: 0xCFD3D6)
        static let disabledChevron = SwiftUI.Color(goopHex: 0x6C737A)
        static let disabledChevronDark = SwiftUI.Color(goopHex: 0x4A5056)
        static let segmentOff = SwiftUI.Color(goopHex: 0x3A3F44)
        static let dialSegmentOff = SwiftUI.Color(goopHex: 0x4A5056)
        static let divider = SwiftUI.Color(goopHex: 0x2C3034)
        static let cardDivider = SwiftUI.Color(goopHex: 0x353B40)
        static let chartGrid = SwiftUI.Color(goopHex: 0x3A4045)
        static let plotGrid = SwiftUI.Color(goopHex: 0x2C3237)
        static let hrLine = SwiftUI.Color(goopHex: 0x9BBBD2)
        static let hrFill = SwiftUI.Color(goopHex: 0x8FB0C8)
        static let trendLine = SwiftUI.Color(goopHex: 0x7FB0E0)
        static let workoutLine = SwiftUI.Color(goopHex: 0x1AA3F5)
        static let insightAction = SwiftUI.Color(goopHex: 0x7489F0)
        static let stageAwake = SwiftUI.Color(goopHex: 0xC9C6CA)
        static let stageLight = SwiftUI.Color(goopHex: 0xA6A1F2)
        static let stageDeep = SwiftUI.Color(goopHex: 0xFB94FB)
        static let stageREM = SwiftUI.Color(goopHex: 0xAC58EF)
        static let stageREMText = SwiftUI.Color(goopHex: 0xC58BF4)
        static let stageUnstaged = SwiftUI.Color(goopHex: 0x4A6072)
        static let zone0 = SwiftUI.Color(goopHex: 0xFDFBFC)
        static let zone1 = SwiftUI.Color(goopHex: 0xAEC2CF)
        static let zone2 = SwiftUI.Color(goopHex: 0x4699C4)
        static let zone3 = SwiftUI.Color(goopHex: 0x59B797)
        static let zone4 = SwiftUI.Color(goopHex: 0xFBAD5F)
        static let zone5 = SwiftUI.Color(goopHex: 0xFD7138)
        static let hatchLight = SwiftUI.Color(goopHex: 0x36383E)
        static let hatchDark = SwiftUI.Color(goopHex: 0x202326)
        static let typicalEdge = SwiftUI.Color(goopHex: 0xE8E8E8)
        static let typicalFill = SwiftUI.Color(goopHex: 0xFFFFFF).opacity(0.11)
        static let trendBand = SwiftUI.Color(goopHex: 0xFFFFFF).opacity(0.08)
        static let highlightColumn = SwiftUI.Color(goopHex: 0xFFFFFF).opacity(0.07)
        static let contributorFillTop = SwiftUI.Color(goopHex: 0x252B30)
        static let contributorFillBottom = SwiftUI.Color(goopHex: 0x1B2024)
        static let insightFillBottom = SwiftUI.Color(goopHex: 0x171C1F)
        static let contributorBorder = SwiftUI.Color(goopHex: 0x262B2F)
        static let notchBorder = SwiftUI.Color(goopHex: 0x2A2F33)
        static let legendFill = SwiftUI.Color(goopHex: 0x090C0D)
        static let insightFillTop = SwiftUI.Color(goopHex: 0x192024)
        static let insightBorderStart = SwiftUI.Color(goopHex: 0x4D3D8C)
        static let insightBorderEnd = SwiftUI.Color(goopHex: 0x32738C)
        static let cardTop = SwiftUI.Color(goopHex: 0x2A3035)
        static let cardBottom = SwiftUI.Color(goopHex: 0x22272B)
        static let tileTop = SwiftUI.Color(goopHex: 0x30353A)
        static let tileBottom = SwiftUI.Color(goopHex: 0x2A2E33)
        static let monitorTop = SwiftUI.Color(goopHex: 0x303439)
        static let monitorBottom = SwiftUI.Color(goopHex: 0x2A2E33)
        static let activitiesFill = SwiftUI.Color(goopHex: 0x292D30)
        static let activityRow = SwiftUI.Color(goopHex: 0x3D4144)
        static let zoneRowFill = SwiftUI.Color(goopHex: 0x2A2D33)
        static let controlFill = SwiftUI.Color(goopHex: 0x2A2E33)
        static let missingFill = SwiftUI.Color(goopHex: 0x2A2E33)
        static let rangeTrack = SwiftUI.Color(goopHex: 0x0D1012)
        static let rangeSelected = SwiftUI.Color(goopHex: 0x2F363C)
        static let rangeText = SwiftUI.Color(goopHex: 0xC9CDD0)
        static let chipFill = SwiftUI.Color(goopHex: 0x2A3036)
        static let chipText = SwiftUI.Color(goopHex: 0xCFD3D6)
        static let vitalChipFill = SwiftUI.Color(goopHex: 0x00F19F).opacity(0.12)
        static let outlineBorder = SwiftUI.Color(goopHex: 0x3B4247)
        static let dateOuter = SwiftUI.Color(goopHex: 0x2F3740)
        static let dateInner = SwiftUI.Color(goopHex: 0x434B53)
        static let tabTop = SwiftUI.Color(goopHex: 0x14181D)
        static let tabBottom = SwiftUI.Color(goopHex: 0x0B0D11)
        static let widgetFill = SwiftUI.Color(goopHex: 0x14181C)
        static let sheetFill = SwiftUI.Color(goopHex: 0x14191D)
        static let naCredit = SwiftUI.Color(goopHex: 0x777777)
        static let strainLight = SwiftUI.Color(goopHex: 0x4FB6F5)
        static let strainPale = SwiftUI.Color(goopHex: 0x7FD0FF)
        static let strainDeep = SwiftUI.Color(goopHex: 0x0B3550)
        static let liveActivityFill = SwiftUI.Color(goopHex: 0x101418)
        static let sheetTop = SwiftUI.Color(goopHex: 0x252C32)
        static let sheetMid = SwiftUI.Color(goopHex: 0x1A1F23)
        static let sheetBottom = SwiftUI.Color(goopHex: 0x151A1D)
        static let backgroundHomeTop = SwiftUI.Color(goopHex: 0x293339)
        static let backgroundHomeUpper = SwiftUI.Color(goopHex: 0x1A222B)
        static let backgroundHomeLower = SwiftUI.Color(goopHex: 0x13171C)
        static let backgroundHomeBase = SwiftUI.Color(goopHex: 0x0E1313)
        static let dialWell = SwiftUI.Color(goopHex: 0x080B0D)
        static let cardVeil = SwiftUI.Color(goopHex: 0x111518)
        static let cardVeilRidge = SwiftUI.Color(goopHex: 0x150F31)
        static let cardVeilContour = SwiftUI.Color(goopHex: 0x021625)
        static let cardVeilAurora = SwiftUI.Color(goopHex: 0x021816)
        static let cardVeilCurrents = SwiftUI.Color(goopHex: 0x051330)
        static let cardVeilGlowHigh = SwiftUI.Color(goopHex: 0x011813)
        static let cardVeilGlowMedium = SwiftUI.Color(goopHex: 0x201102)
        static let cardVeilGlowLow = SwiftUI.Color(goopHex: 0x2E0416)
        static let cardRaise = SwiftUI.Color(goopHex: 0xFFFFFF).opacity(0.04)
        static let gridOnArt = SwiftUI.Color(goopHex: 0xFFFFFF).opacity(0.09)
        static let chipOnArt = SwiftUI.Color(goopHex: 0xFFFFFF).opacity(0.08)
        static let rangeSelectedOnArt = SwiftUI.Color(goopHex: 0xFFFFFF).opacity(0.12)
        static let rangeTrackOnArt = SwiftUI.Color(goopHex: 0x0D1012).opacity(0.85)
        static let glowHighBase = SwiftUI.Color(goopHex: 0x05100E)
        static let glowHighDeep = SwiftUI.Color(goopHex: 0x0A3B34)
        static let glowHighMid = SwiftUI.Color(goopHex: 0x11806A)
        static let glowHighCore = SwiftUI.Color(goopHex: 0x46E8B4)
        static let glowHighAccent = SwiftUI.Color(goopHex: 0x127FA6)
        static let glowMediumBase = SwiftUI.Color(goopHex: 0x100B05)
        static let glowMediumDeep = SwiftUI.Color(goopHex: 0x402A07)
        static let glowMediumMid = SwiftUI.Color(goopHex: 0x9C6410)
        static let glowMediumCore = SwiftUI.Color(goopHex: 0xFFC04A)
        static let glowMediumAccent = SwiftUI.Color(goopHex: 0xB8461E)
        static let glowLowBase = SwiftUI.Color(goopHex: 0x11050B)
        static let glowLowDeep = SwiftUI.Color(goopHex: 0x410A28)
        static let glowLowMid = SwiftUI.Color(goopHex: 0x9C1A55)
        static let glowLowCore = SwiftUI.Color(goopHex: 0xFF6A9A)
        static let glowLowAccent = SwiftUI.Color(goopHex: 0x6A2AB8)
        static let glowMissingBase = SwiftUI.Color(goopHex: 0x090D10)
        static let glowMissingDeep = SwiftUI.Color(goopHex: 0x1D2830)
        static let glowMissingMid = SwiftUI.Color(goopHex: 0x425464)
        static let glowMissingCore = SwiftUI.Color(goopHex: 0xA9BBC8)
        static let glowMissingAccent = SwiftUI.Color(goopHex: 0x3E4E6E)
        static let ridgeSky0 = SwiftUI.Color(goopHex: 0x03041A)
        static let ridgeSky1 = SwiftUI.Color(goopHex: 0x070828)
        static let ridgeSky2 = SwiftUI.Color(goopHex: 0x1E1452)
        static let ridgeSky3 = SwiftUI.Color(goopHex: 0x5A2476)
        static let ridgeSky4 = SwiftUI.Color(goopHex: 0xA2427E)
        static let ridgeSky5 = SwiftUI.Color(goopHex: 0xC25A86)
        static let ridgeMissingSky0 = SwiftUI.Color(goopHex: 0x04060A)
        static let ridgeMissingSky1 = SwiftUI.Color(goopHex: 0x070B11)
        static let ridgeMissingSky2 = SwiftUI.Color(goopHex: 0x141E29)
        static let ridgeMissingSky3 = SwiftUI.Color(goopHex: 0x2A3A4A)
        static let ridgeMissingSky4 = SwiftUI.Color(goopHex: 0x4A5E70)
        static let ridgeMissingSky5 = SwiftUI.Color(goopHex: 0x5E7386)
        static let ridgeLayer0 = SwiftUI.Color(goopHex: 0x2E2062)
        static let ridgeLayer1 = SwiftUI.Color(goopHex: 0x1C1644)
        static let ridgeLayer2 = SwiftUI.Color(goopHex: 0x130F31)
        static let ridgeLayer3 = SwiftUI.Color(goopHex: 0x0C0A22)
        static let ridgeLayer4 = SwiftUI.Color(goopHex: 0x060511)
        static let ridgeMissingLayer0 = SwiftUI.Color(goopHex: 0x263240)
        static let ridgeMissingLayer1 = SwiftUI.Color(goopHex: 0x19222B)
        static let ridgeMissingLayer2 = SwiftUI.Color(goopHex: 0x121920)
        static let ridgeMissingLayer3 = SwiftUI.Color(goopHex: 0x0C1115)
        static let ridgeMissingLayer4 = SwiftUI.Color(goopHex: 0x06080A)
        static let ridgeRim = SwiftUI.Color(goopHex: 0xD6CFFF)
        static let ridgeMissingRim = SwiftUI.Color(goopHex: 0xDCE4EA)
        static let ridgeMist = SwiftUI.Color(goopHex: 0xE07ACC)
        static let ridgeMissingMist = SwiftUI.Color(goopHex: 0x8FA3B3)
        static let moonLight = SwiftUI.Color(goopHex: 0xF2EEE6)
        static let moonShade = SwiftUI.Color(goopHex: 0x282450)
        static let moonHalo = SwiftUI.Color(goopHex: 0xE8E4FF)
        static let starHalo = SwiftUI.Color(goopHex: 0xDCD8FF)
        static let contourRamp0 = SwiftUI.Color(goopHex: 0x03080D)
        static let contourRamp1 = SwiftUI.Color(goopHex: 0x061826)
        static let contourRamp2 = SwiftUI.Color(goopHex: 0x08263B)
        static let contourRamp3 = SwiftUI.Color(goopHex: 0x0A3652)
        static let contourRamp4 = SwiftUI.Color(goopHex: 0x0C4A70)
        static let contourRamp5 = SwiftUI.Color(goopHex: 0x0F6192)
        static let contourRamp6 = SwiftUI.Color(goopHex: 0x1779B3)
        static let contourRamp7 = SwiftUI.Color(goopHex: 0x2A92CF)
        static let contourMissingRamp0 = SwiftUI.Color(goopHex: 0x070A0D)
        static let contourMissingRamp1 = SwiftUI.Color(goopHex: 0x0E1318)
        static let contourMissingRamp2 = SwiftUI.Color(goopHex: 0x161E25)
        static let contourMissingRamp3 = SwiftUI.Color(goopHex: 0x202A33)
        static let contourMissingRamp4 = SwiftUI.Color(goopHex: 0x2B3742)
        static let contourMissingRamp5 = SwiftUI.Color(goopHex: 0x384652)
        static let contourMissingRamp6 = SwiftUI.Color(goopHex: 0x455562)
        static let contourMissingRamp7 = SwiftUI.Color(goopHex: 0x566775)
        static let contourLine = SwiftUI.Color(goopHex: 0xA0D7FF)
        static let contourMissingIndex = SwiftUI.Color(goopHex: 0xCDD6DE)
        static let auroraSkyTop = SwiftUI.Color(goopHex: 0x020509)
        static let auroraSkyMiddle = SwiftUI.Color(goopHex: 0x05101C)
        static let auroraSkyLower = SwiftUI.Color(goopHex: 0x040B14)
        static let auroraSkyBase = SwiftUI.Color(goopHex: 0x03070C)
        static let auroraTeal = SwiftUI.Color(goopHex: 0x3BE3D8)
        static let auroraBlue = SwiftUI.Color(goopHex: 0x4C6EF5)
        static let auroraViolet = SwiftUI.Color(goopHex: 0x9B52EE)
        static let auroraStar = SwiftUI.Color(goopHex: 0xCFE8FF)
        static let currentsSkyTop = SwiftUI.Color(goopHex: 0x04050C)
        static let currentsSkyMiddle = SwiftUI.Color(goopHex: 0x070A16)
        static let currentsSkyBase = SwiftUI.Color(goopHex: 0x05070E)
        static let currentsIndigo = SwiftUI.Color(goopHex: 0x2B2F8F)
        static let currentsBlue = SwiftUI.Color(goopHex: 0x2D63C8)
        static let currentsTeal = SwiftUI.Color(goopHex: 0x22A3B5)
        static let currentsViolet = SwiftUI.Color(goopHex: 0x8C5BE8)
        static let currentsSlate = SwiftUI.Color(goopHex: 0x3A444C)
        static let currentsSteel = SwiftUI.Color(goopHex: 0x56636D)
        static let currentsSilver = SwiftUI.Color(goopHex: 0x7A8893)
        static let currentsPearl = SwiftUI.Color(goopHex: 0xA4B0B8)
        static let currentsHighlightLimit = SwiftUI.Color(goopHex: 0x838383)
        static let backgroundDetailTop = SwiftUI.Color(goopHex: 0x273238)
        static let backgroundDetailUpper = SwiftUI.Color(goopHex: 0x1D252B)
        static let backgroundDetailLower = SwiftUI.Color(goopHex: 0x14191D)
        static let backgroundDetailBase = SwiftUI.Color(goopHex: 0x111619)
        static let barFadeStart = SwiftUI.Color(goopHex: 0x2B3238)
        static let wallpaperTop = SwiftUI.Color(goopHex: 0x3D4A57)
        static let wallpaperMid = SwiftUI.Color(goopHex: 0x1E262D)
        static let wallpaperBottom = SwiftUI.Color(goopHex: 0x2A2230)
        static let dotHole = SwiftUI.Color(goopHex: 0x13181C)
        static let wordmarkDial = SwiftUI.Color(goopHex: 0x8D9499)
        static let vitalTitle = SwiftUI.Color(goopHex: 0xE5E7E9)
        static let typicalKeyEdge = SwiftUI.Color(goopHex: 0xCCCCCC)
        static let stageRing = SwiftUI.Color(goopHex: 0xD0D3D6)
        static let all: [(String, SwiftUI.Color)] = [
            ("sleep", sleep),
            ("recoveryHigh", recoveryHigh),
            ("recoveryMedium", recoveryMedium),
            ("recoveryLow", recoveryLow),
            ("strain", strain),
            ("ringTrack", ringTrack),
            ("positive", positive),
            ("caution", caution),
            ("neutral", neutral),
            ("sufficient", sufficient),
            ("healthOK", healthOK),
            ("dayHR", dayHR),
            ("text1", text1),
            ("text2", text2),
            ("text3", text3),
            ("textSoft", textSoft),
            ("iconMuted", iconMuted),
            ("monitorSub", monitorSub),
            ("legendText", legendText),
            ("bodyText", bodyText),
            ("laneLabel", laneLabel),
            ("tickLabel", tickLabel),
            ("chevronDial", chevronDial),
            ("avatar", avatar),
            ("battery", battery),
            ("disabledChevron", disabledChevron),
            ("disabledChevronDark", disabledChevronDark),
            ("segmentOff", segmentOff),
            ("dialSegmentOff", dialSegmentOff),
            ("divider", divider),
            ("cardDivider", cardDivider),
            ("chartGrid", chartGrid),
            ("plotGrid", plotGrid),
            ("hrLine", hrLine),
            ("hrFill", hrFill),
            ("trendLine", trendLine),
            ("workoutLine", workoutLine),
            ("insightAction", insightAction),
            ("stageAwake", stageAwake),
            ("stageLight", stageLight),
            ("stageDeep", stageDeep),
            ("stageREM", stageREM),
            ("stageREMText", stageREMText),
            ("stageUnstaged", stageUnstaged),
            ("zone0", zone0),
            ("zone1", zone1),
            ("zone2", zone2),
            ("zone3", zone3),
            ("zone4", zone4),
            ("zone5", zone5),
            ("hatchLight", hatchLight),
            ("hatchDark", hatchDark),
            ("typicalEdge", typicalEdge),
            ("typicalFill", typicalFill),
            ("trendBand", trendBand),
            ("highlightColumn", highlightColumn),
            ("contributorFillTop", contributorFillTop),
            ("contributorFillBottom", contributorFillBottom),
            ("insightFillBottom", insightFillBottom),
            ("contributorBorder", contributorBorder),
            ("notchBorder", notchBorder),
            ("insightFillTop", insightFillTop),
            ("insightBorderStart", insightBorderStart),
            ("insightBorderEnd", insightBorderEnd),
            ("cardTop", cardTop),
            ("cardBottom", cardBottom),
            ("tileTop", tileTop),
            ("tileBottom", tileBottom),
            ("monitorTop", monitorTop),
            ("monitorBottom", monitorBottom),
            ("activitiesFill", activitiesFill),
            ("activityRow", activityRow),
            ("zoneRowFill", zoneRowFill),
            ("controlFill", controlFill),
            ("missingFill", missingFill),
            ("rangeTrack", rangeTrack),
            ("rangeSelected", rangeSelected),
            ("rangeText", rangeText),
            ("chipFill", chipFill),
            ("chipText", chipText),
            ("vitalChipFill", vitalChipFill),
            ("outlineBorder", outlineBorder),
            ("dateOuter", dateOuter),
            ("dateInner", dateInner),
            ("tabTop", tabTop),
            ("tabBottom", tabBottom),
            ("widgetFill", widgetFill),
            ("sheetFill", sheetFill),
            ("naCredit", naCredit),
            ("strainLight", strainLight),
            ("strainPale", strainPale),
            ("strainDeep", strainDeep),
            ("liveActivityFill", liveActivityFill),
            ("sheetTop", sheetTop),
            ("sheetMid", sheetMid),
            ("sheetBottom", sheetBottom),
            ("backgroundHomeTop", backgroundHomeTop),
            ("backgroundHomeUpper", backgroundHomeUpper),
            ("backgroundHomeLower", backgroundHomeLower),
            ("backgroundHomeBase", backgroundHomeBase),
            ("dialWell", dialWell),
            ("cardVeil", cardVeil),
            ("cardRaise", cardRaise),
            ("gridOnArt", gridOnArt),
            ("chipOnArt", chipOnArt),
            ("rangeSelectedOnArt", rangeSelectedOnArt),
            ("rangeTrackOnArt", rangeTrackOnArt),
            ("backgroundDetailTop", backgroundDetailTop),
            ("backgroundDetailUpper", backgroundDetailUpper),
            ("backgroundDetailLower", backgroundDetailLower),
            ("backgroundDetailBase", backgroundDetailBase),
            ("barFadeStart", barFadeStart),
            ("wallpaperTop", wallpaperTop),
            ("wallpaperMid", wallpaperMid),
            ("wallpaperBottom", wallpaperBottom),
            ("dotHole", dotHole),
            ("wordmarkDial", wordmarkDial),
            ("vitalTitle", vitalTitle),
            ("typicalKeyEdge", typicalKeyEdge),
            ("stageRing", stageRing),
        ]
    }

    enum Metric {
        static let screenMargin: CGFloat = 16
        static let homeTitleInset: CGFloat = 4
        static let sectionGap: CGFloat = 30
        static let radiusMonitor: CGFloat = 13
        static let radiusActivities: CGFloat = 13
        static let radiusActivityBlock: CGFloat = 8
        static let radiusTile: CGFloat = 12
        static let radiusCard: CGFloat = 14
        static let radiusInsight: CGFloat = 12
        static let radiusLegend: CGFloat = 8
        static let radiusBatteryGround: CGFloat = 8
        static let radiusZoneRow: CGFloat = 12
        static let radiusBar: CGFloat = 3
        static let radiusBadge: CGFloat = 5
        static let radiusPicker: CGFloat = 10
        static let radiusRange: CGFloat = 10
        static let radiusRangeSegment: CGFloat = 8
        static let radiusChip: CGFloat = 6
        static let radiusButton: CGFloat = 12
        static let radiusHairline: CGFloat = 1
        static let radiusMark: CGFloat = 2
        static let radiusSegment: CGFloat = 4
        static let radiusHighlight: CGFloat = 5
        static let radiusBanner: CGFloat = 10
        static let radiusBannerTinted: CGFloat = 12
        static let radiusChoice: CGFloat = 12
        static let radiusLiveActivity: CGFloat = 24
        static let radiusSheet: CGFloat = 26
    }

    enum Opacity {
        static let stale: Double = 0.55
        static let disabled: Double = 0.4
        /// Bands of a level scale that today's value is not in.
        static let otherBand: Double = 0.28
    }

    enum TextStyle: String, CaseIterable {
        case scoreHome
        case scoreDetail
        case scoreWidgetSmall
        case scoreWidgetMedium
        case valueWidgetList
        case valueLock
        case valueRow
        case valueStat
        case valueAverage
        case valueVital
        case valueHours
        case valueZone
        case valueStage
        case valueMid
        case valueSmall
        case valueTiny
        case valueChart
        case axis
        case axisTime
        case compareRow
        case compareTile
        case labelNav
        case labelDialInner
        case labelDial
        case labelCard
        case labelMonitor
        case labelStatus
        case labelSmall
        case labelStage
        case labelLane
        case labelActivity
        case labelAction
        case labelDate
        case labelSegment
        case labelWorkoutTitle
        case labelWidget
        case labelWidgetSmall
        case labelLock
        case heading
        case body
        case bodyMid
        case bodySmall
        case legend
        case time
        case tab
        case axisDay
        case axisDayNumber
        case battery
        case unit
        case labelTiny
        case labelMicro
        case labelStat
        case labelPicker
        case labelRing
        case labelCommit
        case labelTimerPill
        case labelLockRow
        case captionDial
        case captionWidget
        case rowNote
        case chip
        case unitLarge
        case unitSmall
        case valueChip
        case valueBlock
        case valueLiveRow
        case valueTimer
        case scoreLive
        case valueLiveHR
        case valueZoneRange
        case valueLiveStat
        case valueLiveActivityHR
        case valueIsland
        case scoreWidgetHero
        case scoreWidgetRow
        case scoreWidgetList
        case valueWidgetSide
        case valueLockHero
        case valueLockTime
        case valueIslandHR

        var modifier: GoopTextStyle {
            switch self {
            case .scoreHome: GoopTextStyle(size: 30.0, weight: 750, sofia: true, tracking: 0.0, cap: 1, lineHeight: nil)
            case .scoreDetail: GoopTextStyle(size: 76.0, weight: 750, sofia: true, tracking: 0.0, cap: 1, lineHeight: nil)
            case .scoreWidgetSmall: GoopTextStyle(size: 30.0, weight: 750, sofia: true, tracking: 0.0, cap: 1, lineHeight: nil)
            case .scoreWidgetMedium: GoopTextStyle(size: 24.0, weight: 750, sofia: true, tracking: 0.0, cap: 1, lineHeight: nil)
            case .valueWidgetList: GoopTextStyle(size: 15.0, weight: 750, sofia: true, tracking: 0.0, cap: 1, lineHeight: nil)
            case .valueLock: GoopTextStyle(size: 16.0, weight: 750, sofia: true, tracking: 0.0, cap: 1, lineHeight: nil)
            case .valueRow: GoopTextStyle(size: 23.0, weight: 750, sofia: true, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .valueStat: GoopTextStyle(size: 34.0, weight: 750, sofia: true, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .valueAverage: GoopTextStyle(size: 38.0, weight: 750, sofia: true, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .valueVital: GoopTextStyle(size: 31.0, weight: 750, sofia: true, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .valueHours: GoopTextStyle(size: 28.0, weight: 750, sofia: true, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .valueZone: GoopTextStyle(size: 20.0, weight: 750, sofia: true, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .valueStage: GoopTextStyle(size: 18.0, weight: 750, sofia: true, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .valueMid: GoopTextStyle(size: 17.0, weight: 750, sofia: true, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .valueSmall: GoopTextStyle(size: 14.0, weight: 750, sofia: true, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .valueTiny: GoopTextStyle(size: 13.0, weight: 750, sofia: true, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .valueChart: GoopTextStyle(size: 14.0, weight: 750, sofia: true, tracking: 0.0, cap: 1, lineHeight: nil)
            case .axis: GoopTextStyle(size: 11.0, weight: 750, sofia: true, tracking: 0.0, cap: 1, lineHeight: nil)
            case .axisTime: GoopTextStyle(size: 12.0, weight: 750, sofia: true, tracking: 0.0, cap: 1, lineHeight: nil)
            case .compareRow: GoopTextStyle(size: 11.5, weight: 750, sofia: true, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .compareTile: GoopTextStyle(size: 11.0, weight: 750, sofia: true, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .labelNav: GoopTextStyle(size: 13.0, weight: 700, sofia: false, tracking: 0.14, cap: 1.5, lineHeight: nil)
            case .labelDialInner: GoopTextStyle(size: 13.5, weight: 750, sofia: false, tracking: 0.14, cap: 1, lineHeight: 18.2)
            case .labelDial: GoopTextStyle(size: 11.5, weight: 750, sofia: false, tracking: 0.1, cap: 1.5, lineHeight: nil)
            case .labelCard: GoopTextStyle(size: 12.5, weight: 750, sofia: false, tracking: 0.1, cap: 1.5, lineHeight: nil)
            case .labelMonitor: GoopTextStyle(size: 12.0, weight: 750, sofia: false, tracking: 0.1, cap: 1.5, lineHeight: 16.2)
            case .labelStatus: GoopTextStyle(size: 11.5, weight: 750, sofia: false, tracking: 0.1, cap: 1.5, lineHeight: 14.4)
            case .labelSmall: GoopTextStyle(size: 12.0, weight: 750, sofia: false, tracking: 0.1, cap: 1.5, lineHeight: nil)
            case .labelStage: GoopTextStyle(size: 13.0, weight: 750, sofia: false, tracking: 0.1, cap: 1.5, lineHeight: nil)
            case .labelLane: GoopTextStyle(size: 10.5, weight: 750, sofia: false, tracking: 0.09, cap: 1, lineHeight: nil)
            case .labelActivity: GoopTextStyle(size: 13.5, weight: 700, sofia: false, tracking: 0.12, cap: 1.5, lineHeight: nil)
            case .labelAction: GoopTextStyle(size: 12.5, weight: 700, sofia: false, tracking: 0.12, cap: 1.5, lineHeight: nil)
            case .labelDate: GoopTextStyle(size: 12.0, weight: 700, sofia: false, tracking: 0.12, cap: 1.5, lineHeight: nil)
            case .labelSegment: GoopTextStyle(size: 12.5, weight: 700, sofia: false, tracking: 0.0, cap: 1.5, lineHeight: nil)
            case .labelWorkoutTitle: GoopTextStyle(size: 15.0, weight: 750, sofia: false, tracking: 0.12, cap: 1.5, lineHeight: nil)
            case .labelWidget: GoopTextStyle(size: 10.5, weight: 750, sofia: false, tracking: 0.1, cap: 1, lineHeight: nil)
            case .labelWidgetSmall: GoopTextStyle(size: 10.0, weight: 750, sofia: false, tracking: 0.1, cap: 1, lineHeight: nil)
            case .labelLock: GoopTextStyle(size: 8.0, weight: 700, sofia: false, tracking: 0.08, cap: 1, lineHeight: nil)
            case .heading: GoopTextStyle(size: 22.0, weight: 650, sofia: false, tracking: -0.01, cap: 1.6, lineHeight: nil)
            case .body: GoopTextStyle(size: 15.0, weight: 550, sofia: false, tracking: 0.0, cap: 1.6, lineHeight: 21.3)
            case .bodyMid: GoopTextStyle(size: 13.5, weight: 550, sofia: false, tracking: 0.0, cap: 1.6, lineHeight: 18.9)
            case .bodySmall: GoopTextStyle(size: 12.5, weight: 550, sofia: false, tracking: 0.0, cap: 1.6, lineHeight: 18.1)
            case .legend: GoopTextStyle(size: 14.0, weight: 550, sofia: false, tracking: 0.0, cap: 1.6, lineHeight: nil)
            case .time: GoopTextStyle(size: 11.5, weight: 550, sofia: false, tracking: 0.0, cap: 1.6, lineHeight: 18.4)
            case .tab: GoopTextStyle(size: 10.5, weight: 550, sofia: false, tracking: 0.0, cap: 1, lineHeight: nil)
            case .axisDay: GoopTextStyle(size: 12.0, weight: 500, sofia: false, tracking: 0.0, cap: 1, lineHeight: nil)
            case .axisDayNumber: GoopTextStyle(size: 10.5, weight: 500, sofia: false, tracking: 0.0, cap: 1, lineHeight: nil)
            case .battery: GoopTextStyle(size: 13.0, weight: 550, sofia: false, tracking: 0.0, cap: 1.5, lineHeight: nil)
            case .unit: GoopTextStyle(size: 13.0, weight: 500, sofia: false, tracking: 0.0, cap: 1.35, lineHeight: nil)
            case .labelTiny: GoopTextStyle(size: 11, weight: 750, sofia: false, tracking: 0.10, cap: 1.5, lineHeight: nil)
            case .labelMicro: GoopTextStyle(size: 10, weight: 750, sofia: false, tracking: 0.10, cap: 1.5, lineHeight: nil)
            case .labelStat: GoopTextStyle(size: 10.5, weight: 750, sofia: false, tracking: 0.10, cap: 1.5, lineHeight: nil)
            case .labelPicker: GoopTextStyle(size: 13.5, weight: 750, sofia: false, tracking: 0.10, cap: 1.5, lineHeight: nil)
            case .labelRing: GoopTextStyle(size: 12.5, weight: 750, sofia: false, tracking: 0.14, cap: 1.5, lineHeight: nil)
            case .labelCommit: GoopTextStyle(size: 14, weight: 750, sofia: false, tracking: 0.14, cap: 1.5, lineHeight: nil)
            case .labelTimerPill: GoopTextStyle(size: 8, weight: 750, sofia: false, tracking: 0.10, cap: 1.5, lineHeight: nil)
            case .labelLockRow: GoopTextStyle(size: 11, weight: 750, sofia: false, tracking: 0.08, cap: 1, lineHeight: nil)
            case .captionDial: GoopTextStyle(size: 10.5, weight: 550, sofia: false, tracking: 0, cap: 1.6, lineHeight: nil)
            case .captionWidget: GoopTextStyle(size: 10, weight: 550, sofia: false, tracking: 0, cap: 1, lineHeight: nil)
            case .rowNote: GoopTextStyle(size: 12, weight: 550, sofia: false, tracking: 0, cap: 1.6, lineHeight: nil)
            case .chip: GoopTextStyle(size: 11.5, weight: 550, sofia: false, tracking: 0, cap: 1.6, lineHeight: nil)
            case .unitLarge: GoopTextStyle(size: 16, weight: 500, sofia: false, tracking: 0, cap: 1.35, lineHeight: nil)
            case .unitSmall: GoopTextStyle(size: 10, weight: 550, sofia: false, tracking: 0, cap: 1.6, lineHeight: nil)
            case .valueChip: GoopTextStyle(size: 11.5, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .valueBlock: GoopTextStyle(size: 21, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .valueLiveRow: GoopTextStyle(size: 20, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .valueTimer: GoopTextStyle(size: 44, weight: 750, sofia: true, tracking: 0.02, cap: 1, lineHeight: nil)
            case .scoreLive: GoopTextStyle(size: 68, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .valueLiveHR: GoopTextStyle(size: 46, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .valueZoneRange: GoopTextStyle(size: 13, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .valueLiveStat: GoopTextStyle(size: 22, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .valueLiveActivityHR: GoopTextStyle(size: 40, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .valueIsland: GoopTextStyle(size: 18, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .scoreWidgetHero: GoopTextStyle(size: 42, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .scoreWidgetRow: GoopTextStyle(size: 28, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .scoreWidgetList: GoopTextStyle(size: 22, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .valueWidgetSide: GoopTextStyle(size: 20, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .valueLockHero: GoopTextStyle(size: 22, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .valueLockTime: GoopTextStyle(size: 12, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            case .valueIslandHR: GoopTextStyle(size: 30, weight: 750, sofia: true, tracking: 0, cap: 1, lineHeight: nil)
            }
        }
    }

    enum Gradient {
        static let contributorFill = LinearGradient(colors: [Color.contributorFillTop, Color.contributorFillBottom], startPoint: .top, endPoint: .bottom)
        static let insightFill = LinearGradient(colors: [Color.insightFillTop, Color.insightFillBottom], startPoint: .top, endPoint: .bottom)
        static let card = LinearGradient(colors: [Color.cardTop, Color.cardBottom], startPoint: .top, endPoint: .bottom)
        static let tile = LinearGradient(colors: [Color.tileTop, Color.tileBottom], startPoint: .top, endPoint: .bottom)
        static let monitor = LinearGradient(colors: [Color.monitorTop, Color.monitorBottom], startPoint: .top, endPoint: .bottom)
        static let tab = LinearGradient(colors: [Color.tabTop, Color.tabBottom], startPoint: .top, endPoint: .bottom)
        static let insightBorder = LinearGradient(colors: [Color.insightBorderStart, Color.insightBorderEnd], startPoint: .leading, endPoint: .trailing)
        static let sheet = LinearGradient(colors: [Color.sheetTop, Color.sheetMid, Color.sheetBottom], startPoint: .top, endPoint: .bottom)
        static let hoursBar = LinearGradient(colors: [Color.barFadeStart, Color.hrFill], startPoint: .leading, endPoint: .trailing)
        static let baselineNeedBar = LinearGradient(colors: [Color.barFadeStart, Color.dialSegmentOff], startPoint: .leading, endPoint: .trailing)
        static let hrArea = LinearGradient(colors: [Color.hrFill.opacity(0.28), Color.hrFill.opacity(0)], startPoint: .top, endPoint: .bottom)
        static let workoutArea = LinearGradient(colors: [Color.strain.opacity(0.35), Color.strain.opacity(0)], startPoint: .top, endPoint: .bottom)
        static let widgetWallpaper = LinearGradient(stops: [.init(color: Color.wallpaperTop, location: 0), .init(color: Color.wallpaperMid, location: 0.6), .init(color: Color.wallpaperBottom, location: 1)], startPoint: UnitPoint(x: 0.329, y: 0.03), endPoint: UnitPoint(x: 0.671, y: 0.97))
        static var homeBackground: some View { GoopBackground(detail: false) }
        static var detailBackground: some View { GoopBackground(detail: true) }
    }

    struct GlowPalette: Sendable {
        let base: SwiftUI.Color
        let deep: SwiftUI.Color
        let mid: SwiftUI.Color
        let core: SwiftUI.Color
        let accent: SwiftUI.Color

        static let high = Self(base: Color.glowHighBase, deep: Color.glowHighDeep,
                                        mid: Color.glowHighMid, core: Color.glowHighCore, accent: Color.glowHighAccent)
        static let medium = Self(base: Color.glowMediumBase, deep: Color.glowMediumDeep,
                                          mid: Color.glowMediumMid, core: Color.glowMediumCore, accent: Color.glowMediumAccent)
        static let low = Self(base: Color.glowLowBase, deep: Color.glowLowDeep,
                                       mid: Color.glowLowMid, core: Color.glowLowCore, accent: Color.glowLowAccent)
        static let missing = Self(base: Color.glowMissingBase, deep: Color.glowMissingDeep,
                                           mid: Color.glowMissingMid, core: Color.glowMissingCore, accent: Color.glowMissingAccent)
    }

    struct RidgePalette: Sendable {
        let sky: [SwiftUI.Color]
        let layers: [SwiftUI.Color]
        let rim: SwiftUI.Color
        let mist: SwiftUI.Color

        var top: SwiftUI.Color { sky[0] }
        var base: SwiftUI.Color { layers[4] }

        static let staged = Self(
            sky: [Color.ridgeSky0, Color.ridgeSky1, Color.ridgeSky2, Color.ridgeSky3, Color.ridgeSky4, Color.ridgeSky5],
            layers: [Color.ridgeLayer0, Color.ridgeLayer1, Color.ridgeLayer2, Color.ridgeLayer3, Color.ridgeLayer4],
            rim: Color.ridgeRim, mist: Color.ridgeMist
        )
        static let missing = Self(
            sky: [Color.ridgeMissingSky0, Color.ridgeMissingSky1, Color.ridgeMissingSky2, Color.ridgeMissingSky3, Color.ridgeMissingSky4, Color.ridgeMissingSky5],
            layers: [Color.ridgeMissingLayer0, Color.ridgeMissingLayer1, Color.ridgeMissingLayer2, Color.ridgeMissingLayer3, Color.ridgeMissingLayer4],
            rim: Color.ridgeMissingRim, mist: Color.ridgeMissingMist
        )
    }

    struct ContourPalette: Sendable {
        let ramp: [SwiftUI.Color]
        let line: SwiftUI.Color
        let index: SwiftUI.Color
        let lineOpacity: CGFloat
        let indexOpacity: CGFloat

        static let measured = Self(
            ramp: [Color.contourRamp0, Color.contourRamp1, Color.contourRamp2, Color.contourRamp3, Color.contourRamp4, Color.contourRamp5, Color.contourRamp6, Color.contourRamp7],
            line: Color.contourLine, index: Color.strainPale, lineOpacity: 0.17, indexOpacity: 0.28
        )
        static let missing = Self(
            ramp: [Color.contourMissingRamp0, Color.contourMissingRamp1, Color.contourMissingRamp2, Color.contourMissingRamp3, Color.contourMissingRamp4, Color.contourMissingRamp5, Color.contourMissingRamp6, Color.contourMissingRamp7],
            line: Color.text1, index: Color.contourMissingIndex, lineOpacity: 0.13, indexOpacity: 0.23
        )
    }

    struct CardGlass: Hashable, Sendable {
        let veil: SwiftUI.Color
        let veilOpacity: Double
        let rim: SwiftUI.Color?
        let tintSource: SwiftUI.Color?

        static let ridge = Self(veil: Color.cardVeilRidge, veilOpacity: 0.35, rim: Color.ridgeRim, tintSource: Color.ridgeLayer0)
        static let ridgeMissing = Self.missing(veilOpacity: 0.45)
        static let contour = Self(veil: Color.cardVeilContour, veilOpacity: 0.80, rim: Color.contourLine, tintSource: Color.contourRamp5)
        static let aurora = Self(veil: Color.cardVeilAurora, veilOpacity: 0.65, rim: Color.auroraTeal, tintSource: Color.auroraTeal)
        static let currents = Self(veil: Color.cardVeilCurrents, veilOpacity: 0.25, rim: Color.currentsTeal, tintSource: Color.currentsBlue)

        static func glow(_ band: Band3?) -> Self {
            switch band {
            case .high: Self(veil: Color.cardVeilGlowHigh, veilOpacity: 0.75, rim: Color.glowHighCore, tintSource: Color.glowHighMid)
            case .medium: Self(veil: Color.cardVeilGlowMedium, veilOpacity: 0.75, rim: Color.glowMediumCore, tintSource: Color.glowMediumMid)
            case .low: Self(veil: Color.cardVeilGlowLow, veilOpacity: 0.75, rim: Color.glowLowCore, tintSource: Color.glowLowMid)
            case .unknown, nil: .missing(veilOpacity: 0.75)
            }
        }

        static func missing(veilOpacity: Double) -> Self {
            Self(veil: Color.cardVeil, veilOpacity: veilOpacity, rim: nil, tintSource: nil)
        }

        /// Cards over the inner screens' echo: every style's veil at one opacity, with its rim (background-spec.md §15.5).
        static let innerVeilOpacity: Double = 0.35

        var withoutRim: Self { Self(veil: veil, veilOpacity: veilOpacity, rim: nil, tintSource: tintSource) }

        static func inner(_ glass: Self) -> Self {
            Self(veil: glass.veil, veilOpacity: innerVeilOpacity, rim: glass.rim, tintSource: glass.tintSource)
        }
    }

    /// The inner screens' echo of the Home art (background-spec.md §15.5).
    enum Echo {
        /// The echo's brightest pixel, as relative luminance. Keeps Recovery red at 3:1 and `zone5` text at 4.5:1 anywhere on it.
        static let cap: Double = 0.034
    }
}

extension SwiftUI.Color {
    init(goopHex: UInt32) {
        self.init(.sRGB, red: Double((goopHex >> 16) & 255) / 255, green: Double((goopHex >> 8) & 255) / 255, blue: Double(goopHex & 255) / 255, opacity: 1)
    }
}

extension View {
    func goop(_ style: Goop.TextStyle) -> some View { modifier(style.modifier) }
}

struct GoopBackground: View {
    var detail = false
    var body: some View {
        GeometryReader { geometry in
            let positions: [CGFloat] = detail ? [0, 200, 420, 760] : [0, 224, 459, 740]
            let colors: [SwiftUI.Color] = detail ? [Goop.Color.backgroundDetailTop, Goop.Color.backgroundDetailUpper, Goop.Color.backgroundDetailLower, Goop.Color.backgroundDetailBase] : [Goop.Color.backgroundHomeTop, Goop.Color.backgroundHomeUpper, Goop.Color.backgroundHomeLower, Goop.Color.backgroundHomeBase]
            LinearGradient(stops: zip(positions, colors).map { .init(color: $1, location: $0 / max(geometry.size.height, positions.last!)) }, startPoint: .top, endPoint: .bottom)
        }.ignoresSafeArea().accessibilityHidden(true)
    }
}

struct RestorativeSwatch: View {
    var body: some View {
        ZStack {
            Goop.Color.stageREM
            Path { p in p.move(to: .zero); p.addLine(to: CGPoint(x: 15, y: 0)); p.addLine(to: CGPoint(x: 0, y: 15)); p.closeSubpath() }.fill(Goop.Color.stageDeep)
        }.frame(width: 15, height: 15).clipShape(RoundedRectangle(cornerRadius: Goop.Metric.radiusMark)).accessibilityHidden(true)
    }
}
