import AppDomain
import Foundation
import HomeFeature
import Localization

public struct HomeState: Sendable, Equatable {
    let state: HomeFeature.ViewState
    let localized: Localizer

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.state == rhs.state }

    public var cards: [HomeCard] { (state.cards.loadedOrPrevious ?? []).map { HomeCard(card: $0, localized: localized) } }
    public var isLoading: Bool { state.cards.is(.loading) }
    public var importError: String? { state.importErrorMessage }
    public var isLoadFailed: Bool { state.isLoadFailed }
    public var isSaveFailed: Bool { state.isSaveFailed }
    /// "2 saved models couldn't be read…"; none when all were.
    public var unreadableText: String? {
        state.unreadableCount > 0 ? localized(L.Resource.Home.unreadable(state.unreadableCount)) : nil
    }
    public var isFilePickerOpen: Bool { state.isFilePickerOpen }
    public var isCreditsOpen: Bool { state.isCreditsSheetOpen }
    public var isCreationOpen: Bool { state.isCreationSheetOpen }
    public var isCompact: Bool { state.isCompact }

    // The new model being named
    public var draftName: String { state.draftName }
    public var fields: [FieldChoice] { ModelField.allCases.map { FieldChoice(field: $0, isSelected: $0 == state.draftField, localized: localized) } }
    /// "Restore 3 sample models"; none when every sample is there.
    public var restoreSamplesText: String? {
        state.restorableSampleCount > 0 ? localized(L.Resource.Home.restoreSamples(state.restorableSampleCount)) : nil
    }
}

public struct HomeCard: Sendable, Equatable {
    let card: HomeFeature.DocumentCard
    let localized: Localizer

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.card == rhs.card }

    public var id: String { card.id.uuidString }
    public var name: String { card.name }
    public var summary: String { card.description }
    /// "T½ 8.0 d"; none without a half-life.
    public var halfLifeText: String? {
        card.halfLife > 0
            ? "\(localized(L.Resource.domain(card.field.lingo.halfLifeLabel))) \(card.halfLifeText) \(localized(L.Resource.domain(card.field.units.time.symbol)))"
            : nil
    }
    public var compartmentCountText: String { card.compartmentCountText }
    public var connectionCountText: String { card.connectionCountText }
    /// The compartments' tints, each by its hue in degrees.
    public var hues: [Double] { card.tints.map(\.hue) }
}

/// A field a model can be in, as a list offers it.
public struct FieldChoice: Sendable, Equatable {
    let field: ModelField
    public let isSelected: Bool
    let localized: Localizer

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.field == rhs.field && lhs.isSelected == rhs.isSelected }

    public var id: String { field.rawValue }
    public var name: String { localized(L.Resource.domain(field.lingo.fieldName)) }
    /// "Nuclide · Intake · Elimination"
    public var words: String {
        [field.lingo.substanceName, field.lingo.intakeLabel, field.lingo.eliminationLabel].map { localized(L.Resource.domain($0)) }.joined(separator: " · ")
    }
}

public struct HomeAction: Sendable {
    let action: HomeFeature.ViewAction

    public static func retryLoading() -> HomeAction { .init(action: .retryLoading) }
    public static func retrySaving() -> HomeAction { .init(action: .retrySaving) }
    public static func openFilePicker() -> HomeAction { .init(action: .openFilePicker) }
    public static func closeFilePicker() -> HomeAction { .init(action: .filePickerDismissed) }
    public static func openCredits() -> HomeAction { .init(action: .openCredits) }
    public static func closeCredits() -> HomeAction { .init(action: .closeCredits) }
    public static func openCreation() -> HomeAction { .init(action: .openCreationSheet) }
    public static func cancelCreation() -> HomeAction { .init(action: .dismissCreationSheet) }
    public static func setField(_ field: FieldChoice) -> HomeAction { .init(action: .setDraftField(field.field)) }
    public static func setName(_ name: String) -> HomeAction { .init(action: .setDraftName(name)) }
    /// Makes the model `state` describes.
    public static func create(_ state: HomeState) -> HomeAction {
        .init(action: .newDocument(field: state.state.draftField, name: state.state.draftName))
    }
    public static func restoreSamples() -> HomeAction { .init(action: .restoreSampleModels) }
    public static func edit(_ card: HomeCard) -> HomeAction { .init(action: .editDocument(card.card.document)) }
    public static func calculate(_ card: HomeCard) -> HomeAction { .init(action: .calculateDocument(card.card.document)) }
    public static func duplicate(_ card: HomeCard) -> HomeAction { .init(action: .duplicateDocument(card.card.id)) }
    public static func delete(_ card: HomeCard) -> HomeAction { .init(action: .deleteDocument(card.card.id)) }
    /// A picked file, read by its name's extension.
    public static func importFile(_ name: String, _ content: [UInt8]) -> HomeAction {
        switch (name as NSString).pathExtension.lowercased() {
        case "json": .init(action: .importJSON(Data(content)))
        case "csv": .init(action: .importCSV(Data(content)))
        default: .init(action: .importXML(Data(content)))
        }
    }
}
