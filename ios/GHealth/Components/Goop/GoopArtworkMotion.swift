import SwiftUI
import UIKit

enum GoopHomeMotion: String, CaseIterable, Identifiable {
    case still, breathe

    static let preference = "goop.background.motion"

    var id: Self { self }
    var title: String { self == .still ? "Still" : "Breathe" }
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
        private let animationKey = "home.breathe"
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
            view.layer.removeAnimation(forKey: animationKey)
            guard visible, let breathsPerMinute, breathsPerMinute.isFinite, breathsPerMinute > 0 else { return }
            let halfBreath = 30 / breathsPerMinute
            guard halfBreath.isFinite, halfBreath > 0 else { return }
            let animation = CABasicAnimation(keyPath: "opacity")
            animation.fromValue = 1.0
            animation.toValue = 0.96
            animation.duration = halfBreath
            animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            animation.autoreverses = true
            animation.repeatCount = .infinity
            view.layer.add(animation, forKey: animationKey)
        }
    }
}
