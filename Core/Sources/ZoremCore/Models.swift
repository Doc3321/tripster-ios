import Foundation

public enum Language: String, Sendable { case he, en }

/// Supplier text. Some places have only one language, so fall back to the other one.
public struct Localized: Codable, Hashable, Sendable {
    public var he: String?
    public var en: String?
    public init(he: String? = nil, en: String? = nil) { self.he = he; self.en = en }
    public func text(_ language: Language) -> String {
        let (first, second) = language == .he ? (he, en) : (en, he)
        return (first?.isEmpty == false ? first : second)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}

public struct Price: Codable, Hashable, Sendable {
    public var amount: Double
    public var currency: String
    public var unit: String
    public var checkedAt: String
}

public struct Coords: Codable, Hashable, Sendable { public var lat: Double; public var lng: Double }

public struct Place: Codable, Hashable, Identifiable, Sendable {
    public var slug: String
    public var kind: String
    public var title: Localized
    public var place: Localized
    public var isAbroad: Bool
    public var featured: Bool
    public var image: String?
    public var price: Price?
    public var status: String
    public var coords: Coords?
    public var id: String { slug }
}

public struct PlaceDetail: Codable, Hashable, Sendable {
    public var slug: String
    public var title: Localized
    public var place: Localized
    public var price: Price?
    public var status: String
    public var hotelSlug: String?
    public var images: [String]
    public var summary: Localized?
    public var description: Localized?
    public var amenities: [String]
    public var includes: [Localized]
    public var rooms: [String]
    public var address: String?
    public var checkin: String?
    public var checkout: String?
    public var coords: Coords?
    public var guardianConsent: Bool
    public var webPath: String
}

public enum Stage: String, Codable, CaseIterable, Sendable {
    case dates = "DATES", destination = "DESTINATION", stay = "STAY", decided = "DECIDED"
    /// The kind of option the group suggests and votes on at this stage.
    public var optionKind: String? {
        switch self { case .dates: "DATE"; case .destination: "DESTINATION"; case .stay: "STAY"; case .decided: nil }
    }
}

public struct Member: Codable, Hashable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var isOrganizer: Bool
}

public struct TripOption: Codable, Hashable, Identifiable, Sendable {
    public struct Meta: Codable, Hashable, Sendable { public var hotelSlug: String? }
    public var id: String
    public var kind: String
    public var label: String
    public var meta: Meta?
    public var proposedBy: String
    public var voters: [String]
    public var voteCount: Int
    public var mine: Bool
}

public struct Trip: Codable, Hashable, Sendable {
    public var code: String
    public var title: String
    public var emoji: String
    public var stage: Stage
    public var members: [Member]
    public var me: Member?
    public var options: [TripOption]

    public func options(for stage: Stage) -> [TripOption] {
        guard let kind = stage.optionKind else { return [] }
        return options.filter { $0.kind == kind }
    }
    /// Most votes; a tie goes to the option suggested first. Nil until someone votes.
    public func leader(for stage: Stage) -> TripOption? {
        options(for: stage).reduce(nil as TripOption?) { best, o in o.voteCount > (best?.voteCount ?? 0) ? o : best }
    }
}

/// Wraps text a person typed in Unicode isolates (U+2068, U+2069), so a Latin name inside a Hebrew
/// sentence, or the other way round, keeps its own direction and never moves the words around it.
public func isolate(_ text: String) -> String { text.isEmpty ? "" : "\u{2068}\(text)\u{2069}" }

/// Finds the trip code in a share link (…/he/trip/abc234) or in a code typed by hand.
public func tripCode(from input: String) -> String? {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    var candidate = text
    if text.contains("/") {
        let parts = (URL(string: text)?.path ?? text).split(separator: "/").map(String.init)
        guard let i = parts.lastIndex(of: "trip"), i + 1 < parts.count else { return nil }
        candidate = parts[i + 1]
    }
    candidate = candidate.lowercased()
    let ok = (4...12).contains(candidate.count) && candidate.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) }
    return ok ? candidate : nil
}

public func search(_ places: [Place], query: String, abroad: Bool? = nil) -> [Place] {
    let fold = { (s: String) in s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
    let q = fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
    return places.filter { p in
        if let abroad, p.isAbroad != abroad { return false }
        if q.isEmpty { return true }
        return [p.title.he, p.title.en, p.place.he, p.place.en].contains { $0.map(fold)?.contains(q) ?? false }
    }
}
