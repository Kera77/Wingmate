import AppKit
import SwiftUI

/// The modules a swipe passes over: their last look stands in for them (spec M-20).
@MainActor
final class PagePassing {
    /// The last look of each module, kept when it was left.
    var snapshots: [FeatureID: NSImage] = [:]
    /// Takes a picture of the current page; set by the controller.
    var capture: () -> NSImage? = { nil }
    var settle: Task<Void, Never>?
    /// When the notch opened: a page left at once was never seen, so no picture is taken of it (spec RF-22).
    var openedAt = Date.distantPast
    var neighbours: Task<Void, Never>?
    /// The opening animation is over by then.
    static let neighboursDelay: Duration = .milliseconds(500)
    /// How long the swipe rests before the module it stopped on is built.
    static let settleDelay: Duration = .milliseconds(200)
}

extension NotchViewModel {
    /// The notch opens on the shown module alone; its unseen neighbours (for the swipe) are built once
    /// the opening is over: a heavy one, e.g. the Tray beside the Notes, made it stutter (spec RF-22).
    func openPages() {
        passing.openedAt = Date()
        reveal.buildsNeighbours = false
        passing.neighbours?.cancel()
        passing.neighbours = Task { [weak self] in
            try? await Task.sleep(for: PagePassing.neighboursDelay)
            guard !Task.isCancelled else { return }
            self?.reveal.buildsNeighbours = true
        }
    }

    /// Closed, the next module is prepared alone (spec D-76).
    func dropNeighbours() {
        passing.neighbours?.cancel()
        if reveal.buildsNeighbours { reveal.buildsNeighbours = false }
    }

    /// Keeps the current module's look before it is left; a pick by click or shortcut builds the
    /// new module at once (spec M-20).
    func leavePage(passing isPassing: Bool = false) {
        // Closed, only the module about to open is built, not the two beside it too (spec D-76).
        if isExpanded, !reveal.buildsNeighbours { reveal.buildsNeighbours = true }
        if liveCenter == nil, isExpanded, !isShowingSettings, !isShowingToggles,
           Date().timeIntervalSince(passing.openedAt) > 0.5, let image = passing.capture() {
            passing.snapshots[currentFeature] = image
        }
        if !isPassing, liveCenter != nil {
            passing.settle?.cancel()
            liveCenter = nil
        }
    }

    /// A swipe step over the icons: the modules it passes are not built, only the one it stops on (spec M-20).
    func pass(by steps: Int) {
        if liveCenter == nil {
            leavePage(passing: true)
            liveCenter = currentFeature
        }
        step(by: steps, passing: true)
        passing.settle?.cancel()
        passing.settle = Task { [weak self] in
            try? await Task.sleep(for: PagePassing.settleDelay)
            guard !Task.isCancelled, let self, self.liveCenter != nil else { return }
            withAnimation(Motion.quick) { self.liveCenter = nil }
        }
    }
}

/// A module a swipe passes over: its snapshot, or its icon and name until it has one (spec M-20).
struct PassingPage: View {
    let feature: FeatureID
    let snapshot: NSImage?

    var body: some View {
        ZStack {
            VStack(spacing: 8) {
                Image(symbol: feature.symbolName).font(.system(size: 26, weight: .medium))
                Text(feature.title).font(.notch(size: 12, weight: .semibold))
            }
            .foregroundStyle(.white.opacity(0.45))
            if let snapshot {
                Image(nsImage: snapshot).resizable().interpolation(.medium)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
