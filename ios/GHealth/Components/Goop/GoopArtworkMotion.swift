import SwiftUI
import UIKit

enum GoopHomeMotion: String, CaseIterable, Identifiable {
    case still, breathe

    static let preference = "goop.background.motion"

    var id: Self { self }
    var title: String { self == .still ? "Still" : "Breathe" }

    /// The rate Home breathes at, or nil when it holds still: Breathe off, Home hidden, Reduce Motion,
    /// Low Power Mode, or no measured rate. Increase Contrast draws Classic, which never reaches here.
    static func breathsPerMinute(_ motion: Self, measured: Double?, homeVisible: Bool,
                                 reduceMotion: Bool, lowPower: Bool) -> Double? {
        guard motion == .breathe, homeVisible, !reduceMotion, !lowPower,
              let measured, measured.isFinite, measured > 0 else { return nil }
        return measured
    }
}

/// One breath dims the Home art, and the art slices under the cards, from the drawn art to `exhaleOpacity`
/// and back. It only dims, so the resting frame is the drawn art and every contrast check made on it holds.
enum GoopBreathing {
    /// The exhale trough. The art is dark (mean luminance about 0.02), so only a large swing reads; at 0.62 the
    /// brightest features (moon, glow, curtains, lines) lose about 40% of their light and visibly swell and fade.
    static let exhaleOpacity: Float = 0.62
    static let animationKey = "home.breathe"

    /// Adds the breath to `layer`, or removes it when `breathsPerMinute` is nil. Every layer's cycle starts on the
    /// same media-time boundary (a multiple of the period), so the art and each card slice share one phase
    /// however late they join.
    static func apply(_ breathsPerMinute: Double?, to layer: CALayer) {
        layer.removeAnimation(forKey: animationKey)
        guard let breathsPerMinute, breathsPerMinute.isFinite, breathsPerMinute > 0 else { return }
        let period = 60 / breathsPerMinute
        guard period.isFinite, period > 0 else { return }
        let now = CACurrentMediaTime()
        let start = now - now.truncatingRemainder(dividingBy: period)
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = Float(1)
        animation.toValue = exhaleOpacity
        animation.duration = period / 2
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        animation.autoreverses = true
        animation.repeatCount = .infinity
        animation.beginTime = layer.convertTime(start, from: nil)
        layer.add(animation, forKey: animationKey)
    }
}

struct GoopArtworkCompositor<Artwork: View>: UIViewControllerRepresentable {
    let artwork: Artwork
    let breathsPerMinute: Double?

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller(rootView: artwork)
        controller.view.backgroundColor = .clear
        controller.view.isUserInteractionEnabled = false
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.rootView = artwork
        controller.setBreathingRate(breathsPerMinute)
    }

    static func dismantleUIViewController(_ controller: Controller, coordinator: ()) {
        controller.setBreathingRate(nil)
    }

    final class Controller: UIHostingController<Artwork> {
        private var breathsPerMinute: Double?
        private var visible = false

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            visible = true
            updateAnimation()
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            visible = false
            updateAnimation()
        }

        func setBreathingRate(_ rate: Double?) {
            guard rate != breathsPerMinute else { return }
            breathsPerMinute = rate
            updateAnimation()
        }

        private func updateAnimation() {
            GoopBreathing.apply(visible ? breathsPerMinute : nil, to: view.layer)
        }
    }
}
