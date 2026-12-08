import SwiftUI

struct GoopCommit {
    var title: String
    var symbol: String
    var identifier: String
    var enabled = true
    /// While the commit runs: a spinner replaces the symbol and the button doesn't respond.
    var busy = false
    var accessibilityLabel: String? = nil
    var action: () -> Void
}

struct GoopTaskSheet<Content: View>: View {
    var title: String
    var back: (() -> Void)? = nil
    var closeIdentifier = "sheet-close"
    var commit: GoopCommit? = nil
    /// A one-tap choice with no commit fits its content, and becomes large when that would pass half the screen
    /// (DESIGN.md, Task sheet).
    var fitted = false
    @ViewBuilder var content: () -> Content
    @Environment(\.dismiss) private var dismiss
    @State private var contentHeight: CGFloat = 0
    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Text(title).goop(.labelNav)
                HStack {
                    if let back {
                        Button(action: back) { GoopSymbol(name: "chevron.left", size: 21, color: Goop.Color.text1).frame(width: 44, height: 44) }.accessibilityIdentifier("sheet-back").accessibilityLabel("Back")
                    }
                    Spacer()
                    Button { dismiss() } label: { GoopSymbol(name: "xmark", size: 13).frame(width: 44, height: 44) }.accessibilityIdentifier(closeIdentifier).accessibilityLabel("Close")
                }
            }.frame(height: 50)
            ScrollView {
                content().padding(.horizontal, 16).padding(.bottom, 16)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }.scrollDismissesKeyboard(.interactively).scrollBounceBehavior(.basedOnSize).id(title)
        }
        .safeAreaInset(edge: .bottom) {
            if let commit {
                Button(action: commit.action) {
                    HStack(spacing: 10) {
                        if commit.busy { ProgressView().tint(Goop.Color.text1).frame(width: 18, height: 18) }
                        else { GoopSymbol(name: commit.symbol, size: 18, color: Goop.Color.text1) }
                        Text(commit.title).goop(.labelCommit)
                    }
                        .frame(maxWidth: .infinity).frame(height: 54).background(Goop.Color.strain, in: RoundedRectangle(cornerRadius: Goop.Metric.radiusButton))
                }.accessibilityIdentifier(commit.identifier).accessibilityLabel(commit.accessibilityLabel ?? commit.title).disabled(!commit.enabled || commit.busy).opacity(commit.enabled ? 1 : Goop.Opacity.disabled)
                    .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 8).modifier(GoopCommitBarGround())
            }
        }
        .coordinateSpace(.named(GoopCommitBarGround.space))
        .foregroundStyle(Goop.Color.text1).buttonStyle(.plain).presentationDetents(detents).presentationDragIndicator(.visible)
        .presentationCornerRadius(Goop.Metric.radiusSheet).goopInnerScene(.sheet) { Goop.Gradient.sheet }
    }

    private var detents: Set<PresentationDetent> {
        guard fitted else { return [.large] }
        guard contentHeight > 0 else { return [.medium] }
        // The header and the content; the system adds the bottom inset to a height detent.
        let height = 50 + contentHeight
        return height <= GoopScreen.size.height / 2 ? [.height(height)] : [.large]
    }
}

/// The commit bar's ground (background-spec.md §15.9). The bar floats over the sheet's scrolling form, so it's opaque:
/// today's `sheetBottom` on Classic; on art, its slice of the sheet's echo under the inner glass, so it matches the ground
/// around it; the tinted fill under Reduce Transparency.
struct GoopCommitBarGround: ViewModifier {
    nonisolated static let space = "goop-task-sheet"
    @Environment(\.goopInnerCard) private var innerCard
    @Environment(\.goopInnerEcho) private var innerEcho
    @State private var top: CGFloat = 0

    @ViewBuilder func body(content: Content) -> some View {
        if let innerCard, let innerEcho, !innerCard.reduceTransparency {
            content
                .background {
                    ZStack {
                        GoopEchoSlice(echo: innerEcho, top: top).equatable()
                        GoopCardGround(kind: .bar, radius: 0)
                    }
                    .ignoresSafeArea(edges: .bottom)
                }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.space)).minY } action: { top = $0 }
        } else if innerCard != nil {
            content.background { GoopCardGround(kind: .bar, radius: 0).ignoresSafeArea(edges: .bottom) }
        } else {
            content.background(Goop.Color.sheetBottom)
        }
    }
}

struct GoopSectionLabel: View {
    var title: String
    var body: some View {
        Text(title).goop(.labelCard).foregroundStyle(Goop.Color.iconMuted).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
    }
}

struct GoopSearchField: View {
    var prompt: String
    @Binding var text: String
    var identifier: String
    var body: some View {
        HStack(spacing: 10) {
            GoopSymbol(name: "magnifyingglass", size: 15, color: Goop.Color.chevronDial)
            TextField(prompt, text: $text).goop(.bodyMid).tint(Goop.Color.strain).autocorrectionDisabled().accessibilityIdentifier(identifier)
        }.padding(.horizontal, 12).frame(height: 40).background { GoopCardRaisedGround(radius: Goop.Metric.radiusPicker, classic: Goop.Color.controlFill) }
    }
}

struct GoopChoiceRow: View {
    var symbol: String
    var title: String
    var note: String? = nil
    var selected: Bool
    var identifier: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                GoopSymbol(name: symbol, size: 22, color: selected ? Goop.Color.strainLight : Goop.Color.textSoft).frame(width: 34)
                Text(title).goop(.labelStage)
                Spacer(minLength: 0)
                if let note { Text(note).goop(.rowNote).foregroundStyle(Goop.Color.chevronDial) }
                if selected { GoopSymbol(name: "checkmark.circle.fill", size: 20, color: Goop.Color.strain) }
            }.padding(.horizontal, 12).frame(height: 52)
                // An unselected row has a clear fill, so without this only its symbol and words take a tap.
                .contentShape(RoundedRectangle(cornerRadius: Goop.Metric.radiusChoice))
                .background(selected ? Goop.Color.strain.opacity(0.13) : .clear, in: RoundedRectangle(cornerRadius: Goop.Metric.radiusChoice))
                .overlay { if selected { RoundedRectangle(cornerRadius: Goop.Metric.radiusChoice).strokeBorder(Goop.Color.strain, lineWidth: 1.5) } }
                .overlay(alignment: .bottom) { if !selected { Rectangle().fill(Goop.Color.contributorBorder).frame(height: 1) } }
        }.accessibilityIdentifier(identifier).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
