import Foundation
#if canImport(SwiftUI)
import SwiftUI
#endif

public extension L {
    /// A word the domain carries in English (a field's vocabulary, a unit, a backdrop's name),
    /// in the reader's language: the catalog holds it under the same English key.
    static func domain(_ english: String) -> LocalizedStringKey {
        #if canImport(SwiftUI)
        LocalizedStringKey(english)
        #else
        Phrase(key: english)
        #endif
    }
}

public extension L.Resource {
    /// The same word as a resource, for whoever holds the reader's language to turn into text.
    static func domain(_ english: String) -> LocalizedStringResource {
        #if canImport(SwiftUI)
        LocalizedStringResource(String.LocalizationValue(english))
        #else
        Phrase(key: english)
        #endif
    }
}

/// Turns a resource into text in one language. The world makes it; nothing else asks which language that is.
public typealias Localizer = @Sendable (LocalizedStringResource) -> String

#if canImport(SwiftUI)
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
#else
public extension L {
    /// The keys, which are English: nothing here can find the catalog. An app's world is given `Texts.phrase(in:)`.
    static func localizer(_ locale: Locale) -> Localizer {
        Texts(source: "en-GB", texts: [:]).phrase(in: locale)
    }
}
#endif
