import Foundation
import Localization

/// A field's units and vocabulary in the reader's language, for the texts that have one inside: "Duration (d)",
/// "Add nuclide". Made where the view state is.
public struct FieldWords: Hashable, Sendable {
    public let time: String
    public let rate: String
    public let substance: String
    public let substances: String

    public init(_ field: ModelField, _ localized: Localizer) {
        time = localized(L.Resource.domain(field.units.time.symbol))
        rate = localized(L.Resource.domain(field.units.rate.symbol))
        substance = localized(L.Resource.domain(field.lingo.substanceName))
        substances = localized(L.Resource.domain(field.lingo.substancesLabel))
    }
}
