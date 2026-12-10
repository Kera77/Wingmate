import Foundation
import Observation

/// Following Claude Code sessions at the AI usage ring, each part can be turned off (spec CS-8, CS-26).
@MainActor
@Observable
final class ClaudeSessionSettings {
    static let shared = ClaudeSessionSettings()

    private enum Key {
        static let list = "claudeRingSessions"
        static let popup = "claudeSessionPopup"
        static let deploySkill = "claudeDeploySkill"
    }

    @ObservationIgnored private let defaults: UserDefaults

    /// The running sessions under the ring's limits (spec CS-6).
    var listsSessions: Bool {
        didSet { defaults.set(listsSessions, forKey: Key.list) }
    }

    /// The ring drops down by itself for a new session (spec CS-7).
    var popsUp: Bool {
        didSet { defaults.set(popsUp, forKey: Key.popup) }
    }

    /// The Claude Code skill that reports any project's deploy (spec CS-26).
    var tracksDeploys: Bool {
        didSet {
            defaults.set(tracksDeploys, forKey: Key.deploySkill)
            DeployCommandInstaller.sync(skill: tracksDeploys)
        }
    }

    /// Without the list there is nothing to drop down.
    var dropsDown: Bool { listsSessions && popsUp }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        listsSessions = defaults.object(forKey: Key.list) as? Bool ?? true
        // Off unless turned on: the sessions drop down only when hovered (spec CL-43).
        popsUp = defaults.object(forKey: Key.popup) as? Bool ?? false
        tracksDeploys = defaults.object(forKey: Key.deploySkill) as? Bool ?? true
    }
}
