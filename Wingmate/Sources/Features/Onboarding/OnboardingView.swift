import SwiftUI

/// The tour's page in the notch: a picture, a title and at most two sentences, the step's own
/// controls, dots and Back / Next / Skip tour (spec OB-9, OB-36).
struct OnboardingView: View {
    let controller: OnboardingController
    @Bindable var model: OnboardingModel
    /// The settings' own views, for the Full setup's pages (spec OB-40…OB-42).
    let settingsHost: SettingsView
    let notchHeight: CGFloat
    /// The tallest the panel may be, for the step's scrolling part.
    let maxHeight: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let width: CGFloat = 560
    /// Title, text, buttons and paddings around the scrolling part.
    private static let chrome: CGFloat = 230

    var body: some View {
        Group {
            if model.showsSkipNote {
                skipNote
            } else {
                fullPage
            }
        }
        .padding(.top, notchHeight + 12)
        .padding(.bottom, 14)
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { controller.fit($0) }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
        .animation(reduceMotion ? .easeInOut(duration: 0.2) : Motion.spring, value: model.index)
    }

    /// Title and buttons stay in sight; only the step's content scrolls (spec OB-30, OB-36).
    private var fullPage: some View {
        VStack(spacing: 12) {
            OnboardingHeader(page: model.page)
            pageContent
                .id(model.index)
                .transition(.opacity)
            OnboardingFooter(controller: controller, model: model)
        }
        .padding(.horizontal, 20)
    }

    private var pageHeight: CGFloat { min(maxHeight - notchHeight - Self.chrome, 600) }

    @ViewBuilder private var pageContent: some View {
        switch model.page {
        case .step(let step):
            FittingScroll(maxHeight: pageHeight) {
                OnboardingStepContent(controller: controller, step: step)
            }
        case .module(let feature):
            OnboardingModuleSetup(feature: feature, host: settingsHost, height: pageHeight)
        case .settings(let tab):
            // The page's own Form scrolls inside the tour (spec OB-41).
            settingsHost.page(tab)
                .scrollContentBackground(.hidden)
                .frame(height: max(pageHeight, 200))
        }
    }

    private var skipNote: some View {
        VStack(spacing: 8) {
            Image(systemName: "arrow.counterclockwise.circle").font(.system(size: 30)).foregroundStyle(.secondary)
            Text("You can replay the tour in Settings › General.")
                .font(.callout)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
    }
}

/// A scroll area exactly as tall as its content, up to `maxHeight` (spec OB-30).
struct FittingScroll<Content: View>: View {
    let maxHeight: CGFloat
    @ViewBuilder var content: Content
    @State private var height: CGFloat = 0

    var body: some View {
        ScrollView {
            content
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(max(height, 1), max(maxHeight, 120)))
    }
}

/// The step's picture, title and text.
struct OnboardingHeader: View {
    let page: OnboardingPage

    var body: some View {
        VStack(spacing: 6) {
            Image(symbol: page.symbol)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(Theme.blue)
                .symbolEffect(.pulse, options: .repeating)
                .frame(height: 38)
                .accessibilityHidden(true)
            Text(page.title)
                .font(.title2.weight(.semibold))
            Text(page.text)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Dots, Skip tour, Back and Next (Done on the last step); Quick tour or Full setup on Welcome (spec OB-39).
struct OnboardingFooter: View {
    let controller: OnboardingController
    let model: OnboardingModel

    var body: some View {
        HStack(spacing: 10) {
            if !model.isFirst && !model.isLast {
                Button("Skip tour") { controller.skip() }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            OnboardingDots(index: model.index, count: model.pages.count)
            Spacer()
            if model.isFirst {
                Button("Skip tour") { controller.skip() }
                Button("Full setup") { controller.begin(.full) }
                    .help("Every module and every setting, one page each")
                Button("Quick tour") { controller.begin(.quick) }.keyboardShortcut(.defaultAction)
            } else {
                Button("Back") { controller.back() }
                Button(model.isLast ? "Done" : "Next") { controller.next() }.keyboardShortcut(.defaultAction)
            }
        }
        .controlSize(.large)
    }
}

/// Where the tour stands: dots, or "n / total" when there are too many (spec OB-43).
struct OnboardingDots: View {
    let index: Int
    let count: Int

    var body: some View {
        Group {
            if count > 12 {
                Text("\(index + 1) / \(count)").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 6) {
                    ForEach(0..<count, id: \.self) { item in
                        Circle()
                            .fill(item == index ? Color.white : Color.white.opacity(0.25))
                            .frame(width: 6, height: 6)
                    }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(index + 1) of \(count)")
    }
}
