/// Actions des bords et des coins, indexées par nom (bord ou coin → action).
public struct Layout: Codable, Equatable {
    public var edges: [String: String]
    public var corners: [String: String]

    public init(edges: [String: String] = [:], corners: [String: String] = [:]) {
        self.edges = edges
        self.corners = corners
    }
}

/// Réglage propre à une application.
public struct AppProfile: Codable, Equatable {
    public var name: String
    /// `nil` : Rebord est désactivé dans cette application.
    public var layout: Layout?

    public init(name: String, layout: Layout?) {
        self.name = name
        self.layout = layout
    }
}

public struct Profiles: Codable, Equatable {
    public var general: Layout
    /// Indexé par identifiant d'application.
    public var apps: [String: AppProfile]

    public init(general: Layout = Layout(), apps: [String: AppProfile] = [:]) {
        self.general = general
        self.apps = apps
    }

    public func isDisabled(in app: String?) -> Bool {
        guard let app, let profile = apps[app] else { return false }
        return profile.layout == nil
    }

    /// La disposition qui s'applique quand `app` est au premier plan.
    public func layout(for app: String?) -> Layout {
        app.flatMap { apps[$0]?.layout } ?? general
    }

    /// Modifie la disposition de l'application si elle en a une, sinon la disposition générale.
    public mutating func edit(for app: String?, _ change: (inout Layout) -> Void) {
        if let app, var layout = apps[app]?.layout {
            change(&layout)
            apps[app]?.layout = layout
        } else {
            change(&general)
        }
    }
}
