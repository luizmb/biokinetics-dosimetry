import AppDomain
import Domain
import EditorFeature
import Localization

public struct EditorState: Sendable, Equatable {
    let state: EditorFeature.ViewState
    let localized: Localizer

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.state == rhs.state }

    private func word(_ english: String) -> String { localized(L.Resource.domain(english)) }

    // MARK: The frame

    public var documentName: String { state.documentName }
    /// "docked", "floating" or "sheets": how the panels show.
    public var layout: String {
        switch state.layout {
        case .docked: "docked"
        case .floating: "floating"
        case .sheets: "sheets"
        }
    }
    public var isModelListOpen: Bool { state.isModelListOpen }
    public var isInspectorOpen: Bool { state.isInspectorOpen }
    /// The backdrop shown, by name ("graphPaper").
    public var backdrop: String { state.resolvedBackdrop.rawValue }
    public var issues: [Issue] { zip(state.validationIssues, state.validationIssueTexts).map { Issue($0, localized($1)) } }
    public var issueCountText: String { state.validationIssueCountText }

    // MARK: The document

    /// "document" or "contents".
    public var modelPage: String { state.modelTab.rawValue }
    public var summary: String { state.documentDescription }
    public var isShowingRates: Bool { state.showKValues }
    public var fields: [FieldChoice] { ModelField.allCases.map { FieldChoice(field: $0, isSelected: $0 == state.field, localized: localized) } }
    /// The field's own backdrop first, then every other.
    public var backdrops: [BackdropChoice] {
        [BackdropChoice(backdrop: nil, id: state.field.backdrop.rawValue, name: localized(L.Resource.Common.automatic), isSelected: state.backdrop == nil)]
            + EditorBackdrop.allCases.map { BackdropChoice(backdrop: $0, id: $0.rawValue, name: word($0.title), isSelected: state.backdrop == $0) }
    }
    public var variants: [String] { state.variants }
    /// None while the base model is edited.
    public var editingVariant: String? { state.editingVariant }
    public var renamingVariant: String? { state.renamingVariant }
    public var variantName: String { state.variantRenameDraft }
    public var newVariantName: String { state.newVariantName }

    // MARK: The field's words

    public var substance: String { state.words.substance }
    public var substances: String { state.words.substances }
    /// The heading over one, and over several.
    public var substanceLabel: String { word(state.lingo.substanceName) }
    public var substancesLabel: String { word(state.lingo.substancesLabel) }
    public var halfLifeLabel: String { word(state.lingo.halfLifeLabel) }
    public var isHalfLifeRequired: Bool { state.lingo.isHalfLifeRequired }
    public var intakeLabel: String { word(state.lingo.intakeLabel) }
    public var eliminationLabel: String { word(state.lingo.eliminationLabel) }
    public var timeUnit: String { state.words.time }
    public var rateUnit: String { state.words.rate }

    // MARK: What the model is made of

    public var nuclides: [Nuclide] {
        state.nuclides.map { row in
            let label = word(state.lingo.halfLifeLabel), unit = state.words.time
            return Nuclide(
                row: row,
                halfLifeText: row.halfLife > 0 ? "\(label) \(row.halfLifeText) \(unit)" : nil,
                halfLifeShortText: row.halfLife > 0 ? "\(label) \(row.halfLifeShortText) \(unit)" : nil,
                countText: row.compartmentCount > 0 ? localized(L.Resource.Editor.compartmentCount(row.compartmentCount)) : nil
            )
        }
    }
    public var compartments: [Compartment] { state.compartments.map { Compartment(row: $0) } }
    public var transfers: [Transfer] { state.links.map { Transfer(row: $0) } }
    public var selectedCompartment: Compartment? {
        state.compartments.first { $0.id == state.selectedCompartmentId }.map { Compartment(row: $0) }
    }
    public var selectedTransfer: Transfer? {
        state.links.first { $0.id == state.selectedLinkIndex }.map { Transfer(row: $0) }
    }

    // MARK: The inspector

    /// "details" or "relationships".
    public var inspectorPage: String { state.inspectorTab.rawValue }
    /// A transfer being made; none otherwise.
    public var transferDraft: TransferDraft? { state.transferDraft.map { TransferDraft(draft: $0) } }
}

public struct BackdropChoice: Sendable, Equatable {
    let backdrop: EditorBackdrop?
    /// The backdrop it draws, by name.
    public let id: String
    public let name: String
    public let isSelected: Bool
}

public struct Nuclide: Sendable, Equatable {
    let row: EditorFeature.NuclideRow
    /// "T½ 8.02 d"; none without a half-life.
    public let halfLifeText: String?
    public let halfLifeShortText: String?
    /// "3 compartments"; none when it has none.
    public let countText: String?

    public var id: String { row.id }
    public var name: String { row.name }
    /// As its field shows it.
    public var halfLifeInput: String { row.halfLifeInputText }
    public var isRadioactive: Bool { row.halfLife != 0 }
    public var isDeletable: Bool { row.canDelete }
}

public struct Compartment: Sendable, Equatable {
    let row: EditorFeature.CompartmentRow

    public var id: String { row.id }
    public var nuclide: String { row.nuclideId }
    public var name: String { row.name }
    public var hue: Double { row.tint.hue }
    /// Its place in the palette.
    public var tint: Int { CompartmentTint.allCases.firstIndex(of: row.tint) ?? 0 }
    public var isTracked: Bool { row.follow }
    public var isIntake: Bool { row.intake }
    public var isDisposed: Bool { row.dispose }
    /// As its field shows it.
    public var fractionInput: String { row.fractionInputText }

    /// The palette's hues, in order.
    public static func paletteHues() -> [Double] { CompartmentTint.allCases.map(\.hue) }
}

public struct Transfer: Sendable, Equatable {
    let row: EditorFeature.LinkRow

    public var index: Int { row.id }
    /// "K3"
    public var name: String { "K\(row.id + 1)" }
    public var from: String { row.fromId }
    public var fromName: String { row.fromName }
    public var fromHue: Double { row.fromTint.hue }
    public var to: String { row.toId }
    public var toName: String { row.toName }
    public var toHue: Double { row.toTint.hue }
    public var rateText: String { row.rateText }
    /// As its field shows it.
    public var rateInput: String { row.rateInputText }
}

public struct TransferDraft: Sendable, Equatable {
    let draft: EditorFeature.TransferDraft

    public var from: String? { draft.from }
    public var to: String? { draft.to }
    public var isComplete: Bool { draft.isComplete }
}

public struct EditorAction: Sendable {
    let action: EditorFeature.ViewAction

    private init(_ action: EditorFeature.ViewAction) { self.action = action }

    // The frame
    public static func showModelList(_ isOpen: Bool) -> EditorAction { .init(.setPanel(.modelList, isOpen: isOpen)) }
    public static func showInspector(_ isOpen: Bool) -> EditorAction { .init(.setPanel(.inspector, isOpen: isOpen)) }
    /// "document" or "contents".
    public static func showModelPage(_ page: String) -> EditorAction { .init(.setModelTab(EditorFeature.ModelTab(rawValue: page) ?? .document)) }
    /// "details" or "relationships".
    public static func showInspectorPage(_ page: String) -> EditorAction { .init(.setInspectorTab(EditorFeature.InspectorTab(rawValue: page) ?? .details)) }

    // The document
    public static func rename(_ name: String) -> EditorAction { .init(.renameDocument(name)) }
    public static func describe(_ summary: String) -> EditorAction { .init(.updateDescription(summary)) }
    public static func setField(_ field: FieldChoice) -> EditorAction { .init(.updateField(field.field)) }
    public static func setBackdrop(_ backdrop: BackdropChoice) -> EditorAction { .init(.updateBackdrop(backdrop.backdrop)) }
    public static func toggleRates() -> EditorAction { .init(.toggleKValues) }

    // Variants
    public static func addVariant(_ name: String) -> EditorAction { .init(.addVariant(name: name)) }
    public static func deleteVariant(_ name: String) -> EditorAction { .init(.deleteVariant(name: name)) }
    /// No variant is the base model.
    public static func editVariant(_ name: String?) -> EditorAction { .init(.selectEditingVariant(name)) }
    public static func beginVariantRename(_ name: String) -> EditorAction { .init(.beginVariantRename(name)) }
    public static func typeVariantName(_ name: String) -> EditorAction { .init(.setVariantRenameDraft(name)) }
    public static func endVariantRename() -> EditorAction { .init(.commitVariantRename) }
    public static func cancelVariantRename() -> EditorAction { .init(.cancelVariantRename) }

    // Substances
    public static func addNuclide() -> EditorAction { .init(.addNuclide) }
    public static func renameNuclide(_ id: String, _ name: String) -> EditorAction { .init(.updateNuclideName(id: id, name: name)) }
    public static func typeHalfLife(_ nuclide: String, _ text: String) -> EditorAction { .init(.typeNumber(.halfLife(nuclide: nuclide), text)) }
    public static func deleteNuclide(_ id: String) -> EditorAction { .init(.deleteNuclide(id: id)) }

    // Compartments
    public static func addCompartment() -> EditorAction { .init(.addCompartment) }
    public static func selectCompartment(_ id: String?) -> EditorAction { .init(.selectCompartment(id)) }
    public static func editCompartment(_ id: String) -> EditorAction { .init(.editCompartment(id)) }
    public static func renameCompartment(_ id: String, _ name: String) -> EditorAction { .init(.updateCompartmentName(id: id, name: name)) }
    public static func setTint(_ compartment: String, _ tint: Int) -> EditorAction {
        .init(.updateCompartmentTint(id: compartment, tint: CompartmentTint.allCases.indices.contains(tint) ? CompartmentTint.allCases[tint] : .steel))
    }
    public static func setTracked(_ compartment: String, _ isOn: Bool) -> EditorAction { .init(.updateCompartmentFollow(id: compartment, value: isOn)) }
    public static func setDisposed(_ compartment: String, _ isOn: Bool) -> EditorAction { .init(.updateCompartmentDispose(id: compartment, value: isOn)) }
    public static func setIntake(_ compartment: String, _ isOn: Bool) -> EditorAction { .init(.updateCompartmentIntake(id: compartment, value: isOn)) }
    public static func typeFraction(_ compartment: String, _ text: String) -> EditorAction { .init(.typeNumber(.fraction(compartment: compartment), text)) }
    public static func setNuclide(_ compartment: String, _ nuclide: String) -> EditorAction { .init(.setCompartmentNuclide(compartmentId: compartment, nuclideId: nuclide)) }
    public static func deleteCompartment(_ id: String) -> EditorAction { .init(.deleteCompartment(id: id)) }

    // Transfers
    public static func beginTransfer(_ from: String?, _ to: String?) -> EditorAction { .init(.beginTransfer(from: from, to: to)) }
    public static func setTransferFrom(_ compartment: String?) -> EditorAction { .init(.setTransferFrom(compartment)) }
    public static func setTransferTo(_ compartment: String?) -> EditorAction { .init(.setTransferTo(compartment)) }
    public static func createTransfer() -> EditorAction { .init(.createTransfer) }
    public static func cancelTransfer() -> EditorAction { .init(.cancelTransfer) }
    /// No transfer clears the selection.
    public static func selectTransfer(_ transfer: Transfer?) -> EditorAction { .init(.selectLink(transfer?.row.id)) }
    public static func editTransfer(_ index: Int) -> EditorAction { .init(.editLink(index)) }
    public static func typeRate(_ transfer: Int, _ text: String) -> EditorAction { .init(.typeNumber(.rate(link: transfer), text)) }
    public static func deleteTransfer(_ index: Int) -> EditorAction { .init(.deleteLink(index: index)) }

    /// A number's field was left.
    public static func endNumber() -> EditorAction { .init(.endNumberEditing) }
}
