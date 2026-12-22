import SwiftUI

public extension L {
    /// A word the domain carries in English (a field's vocabulary, a unit, a backdrop's name),
    /// in the reader's language: the catalog holds it under the same English key.
    static func domain(_ english: String) -> LocalizedStringKey {
        LocalizedStringKey(english)
    }
}

public extension L.Resource {
    /// The same word as a resource, for whoever holds the reader's language to turn into text.
    static func domain(_ english: String) -> LocalizedStringResource {
        LocalizedStringResource(String.LocalizationValue(english))
    }
}

/// Turns a resource into text in one language. The world makes it; nothing else asks which language that is.
public typealias Localizer = @Sendable (LocalizedStringResource) -> String

public extension L {
    /// The texts in `locale`'s language.
    static func localizer(_ locale: Locale) -> Localizer {
        { resource in
            var resource = resource
            resource.locale = locale
            return String(localized: resource)
        }
    }
}
