import Observation

/// Turns what people want into the features that are on. Every choice applies at once.
@MainActor
@Observable
final class WelcomeModel {
    enum Step: Int, CaseIterable { case greeting, interests, features }

    private(set) var step = Step.greeting
    private(set) var interests: Set<Interest>
    let settings: SettingsModel

    private var registry: ModuleRegistry { settings.registry }

    /// A new installation starts with a few features. Later the guide starts from the current ones.
    init(settings: SettingsModel, isFirstRun: Bool) {
        self.settings = settings
        let registry = settings.registry
        if isFirstRun {
            interests = Interest.suggested
            let all = Set(registry.features.map(\.descriptor.id))
            registry.setEnabled(false, ids: all.subtracting(Self.features(of: interests)))
        } else {
            interests = Set(Interest.allCases.filter { interest in
                interest.featureIDs.allSatisfy { registry.isEnabled($0) }
            })
        }
    }

    var canContinue: Bool {
        step == .greeting || registry.features.contains { registry.isEnabled($0.descriptor.id) }
    }

    func toggle(_ interest: Interest) {
        if interests.remove(interest) != nil {
            registry.setEnabled(false, ids: interest.featureIDs.subtracting(Self.features(of: interests)))
        } else {
            interests.insert(interest)
            registry.setEnabled(true, ids: interest.featureIDs)
        }
    }

    func move(by change: Int) {
        step = Step(rawValue: step.rawValue + change) ?? step
    }

    private static func features(of interests: Set<Interest>) -> Set<String> {
        interests.reduce(into: []) { $0.formUnion($1.featureIDs) }
    }
}
