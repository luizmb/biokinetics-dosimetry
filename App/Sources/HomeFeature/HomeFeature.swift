import AppDomain
import Domain
import FP
import Foundation
import Parser
import ReactiveConcurrency
import SwiftRex
import SwiftRexReactiveConcurrency
import Localization
import SwiftRexArchitecture
#if canImport(SwiftUI)
import SwiftUI
#endif

/// The root feature — owns both the navigation stack and the document library.
///
/// Merging navigation and document management into a single feature keeps
/// AppState flat and avoids a cross-feature routing layer: the `.editDocument`
/// and `.calculateDocument` view actions are mapped directly to `.push(route)`,
/// which both updates the path and carries the document snapshot into the route.
@Feature
public enum HomeFeature {

    // MARK: - State

    public typealias State = HomeModule.State

    // MARK: - Action

    public typealias Action = HomeModule.Action

    // MARK: - Environment

    public typealias Environment = HomeModule.Environment

    // MARK: - ViewModel

        public struct DocumentCard: Identifiable, Sendable, Equatable {
            public var id: UUID
            public var name: String
            public var description: String
            public var field: ModelField
            public var halfLife: Double
            public var compartmentCount: Int
            public var connectionCount: Int
            /// The numbers above as the card shows them, written by the world where the view
            /// state is made.
            public var halfLifeText: String
            public var compartmentCountText: String
            public var connectionCountText: String
            public var tints: [CompartmentTint]
            public var document: ModelDocument
        }

        public struct ViewState: Sendable, Equatable {
            public var filePicker: Loading<Terminal, Never> = .idle

            /// The picker's presentation as SwiftUI sees it. Derived, so the `Loading` state machine
            /// stays the truth and the binding has a plain `Bool` to read.
            public var isFilePickerOpen: Bool { filePicker.is(.loading) }

            public var cards: Loading<[DocumentCard], DecodingError> = .idle
            public var importErrorMessage: String? = nil
            /// The saved models couldn't be read: the screen says so and offers to try again.
            public var isLoadFailed: Bool = false
            /// Saved models that couldn't be read while others could; 0 when all were.
            public var unreadableCount: Int = 0
            /// Changes that couldn't be written: the screen says so and offers to try again.
            public var isSaveFailed: Bool = false
            public var isCreditsSheetOpen: Bool = false
            public var isCreationSheetOpen: Bool = false
            public var draftField: ModelField = .generic
            public var draftName: String = ""
            /// Deleted sample models that "Restore sample models" would bring back; 0 hides it.
            public var restorableSampleCount: Int = 0

            /// The screen's appearance, read off the state's traits here, in the projection.
            public var isDark: Bool
            /// A narrow (or short) screen, read off the state's traits here.
            public var isCompact: Bool
        }

        public enum ViewAction: Sendable {
            case retryLoading
            case retrySaving
            case openFilePicker
            case openCredits
            case closeCredits
            case filePickerDismissed
            case openCreationSheet
            case dismissCreationSheet
            case setDraftField(ModelField)
            case setDraftName(String)
            case newDocument(field: ModelField, name: String)
            case importXML(Data)
            case importJSON(Data)
            case importCSV(Data)
            case editDocument(ModelDocument)
            case calculateDocument(ModelDocument)
            case deleteDocument(ModelDocument.ID)
            case duplicateDocument(ModelDocument.ID)
            case saveDocument(ModelDocument)
            case restoreSampleModels
        }

    // MARK: - Mappings

    public static let mapState = Reader<Environment, @MainActor @Sendable (State) -> ViewState> { env in { state in
        let importError: String? = state.documents.failed.map { $0.0.localizedDescription }
        return ViewState(
            filePicker: state.filePicker,
            cards: state.documents.map { value in
                value.map { doc in
                    DocumentCard(
                        id: doc.id,
                        name: doc.name,
                        description: doc.description,
                        field: doc.field,
                        halfLife: doc.halfLife,
                        compartmentCount: doc.model.compartments.count,
                        connectionCount: doc.model.connections.count,
                        halfLifeText: env.formatDouble(doc.field.units.time.iso.get(doc.halfLife), 1),
                        compartmentCountText: env.formatInteger(doc.model.compartments.count),
                        connectionCountText: env.formatInteger(doc.model.connections.count),
                        tints: doc.model.compartments
                            .compactMap { doc.visuals[$0.id]?.tint }
                            .prefix(8)
                            .map { $0 },
                        document: doc
                    )
                }
            },
            importErrorMessage: importError,
            isLoadFailed: state.loadFailure != nil,
            unreadableCount: state.loadFailure == nil ? state.unreadable.count : 0,
            isSaveFailed: !state.unsaved.isEmpty,
            isCreditsSheetOpen: state.isCreditsSheetOpen,
            isCreationSheetOpen: state.isCreationSheetOpen,
            draftField: state.draftField,
            draftName: state.draftName,
            // While the saved models are unread, every sample would look deleted, and restoring write over edited ones.
            restorableSampleCount: state.loadFailure == nil
                ? state.documents.loaded.map { SeedDocuments.missing(from: $0, idFor: env.seedId).filter { !state.unreadable.contains($0.id.uuidString) }.count } ?? 0
                : 0,
            isDark: state.traits.isDark,
            isCompact: state.traits.isCompactWidth
        )
    } }

    public static let mapAction = Reader<Environment, @Sendable (ViewAction) -> Action> { _ in { va in
        switch va {
        case .retryLoading:               .loadDocuments
        case .retrySaving:                .retrySaving
        case .openFilePicker:             .openFilePicker
        case .filePickerDismissed:        .filePickerDismissed
        case .openCredits:                .openCredits
        case .closeCredits:               .closeCredits
        case .openCreationSheet:          .openCreationSheet
        case .dismissCreationSheet:       .dismissCreationSheet
        case .setDraftField(let f):       .setDraftField(f)
        case .setDraftName(let n):        .setDraftName(n)
        case .newDocument(let f, let n):  .newDocument(field: f, name: n)
        case .importXML(let d):           .importXML(d)
        case .importJSON(let d):          .importJSON(d)
        case .importCSV(let d):           .importCSV(d)
        case .editDocument(let doc):      .edit(document: doc)
        case .calculateDocument(let doc): .calculate(document: doc)
        case .deleteDocument(let id):     .deleteDocument(id)
        case .duplicateDocument(let id):  .duplicateDocument(id)
        case .saveDocument(let doc):      .saveDocument(doc)
        case .restoreSampleModels:        .restoreSampleModels
        }
    } }

    // MARK: - Lifecycle

    public static func initialState(with _: Void) -> State { .init() }

    public static func behavior() -> Behavior<Action, State, Environment> {
        return .handle { action, context in
            switch action {
            case .openFilePicker:
                return .reduce { $0.filePicker = $0.filePicker.startLoading() }

            case .filePickerDismissed:
                return .reduce { $0.filePicker = .idle }

            case .openCredits:
                return .reduce { $0.isCreditsSheetOpen = true }

            case .closeCredits:
                return .reduce { $0.isCreditsSheetOpen = false }

            case .openCreationSheet:
                return .reduce { $0.isCreationSheetOpen = true; $0.draftField = .generic; $0.draftName = "" }

            case .dismissCreationSheet:
                return .reduce { $0.isCreationSheetOpen = false }

            case .setDraftField(let f):
                return .reduce { $0.draftField = f }

            case .setDraftName(let n):
                return .reduce { $0.draftName = n }

            case .loadDocuments:
                // An earlier failure stands until a load works: samples can't be restored before that.
                return .produce { ctx in
                    ctx.environment.loadAllDocuments().asEffect(Action.loadResult)
                }

            case .loadResult(let result):
                // What was made before this load: there is some only after one that failed, or read just some of the files.
                let made = context.stateBefore?.documents.loadedOrPrevious ?? []
                if case .success(let stored) = result, stored.documents.isEmpty, stored.unreadable.isEmpty, made.isEmpty {
                    // First launch: build seeds using injected seedId, then dispatch seedsReady.
                    return .reduce { $0.loadFailure = nil; $0.unreadable = [] }.produce { ctx in
                        .just(.seedsReady(SeedDocuments.samples(idFor: ctx.environment.seedId).map { $0.localized { ctx.environment.localized(L.Resource.domain($0)) } }))
                    }
                }
                return .reduce { state in
                    switch result {
                    case .success(let stored):
                        let ids = Set(made.map(\.id))
                        state.documents = .loaded(made + stored.documents.filter { !ids.contains($0.id) })
                        state.loadFailure = nil
                        state.unreadable = stored.unreadable
                    case .failure(let error):
                        // What's there stays, so the person can still work.
                        state.loadFailure = error
                    }
                }

            case .newDocument(let field, let name):
                return .produce { ctx in
                    let nuclide = Nuclide(id: "n0", name: field.lingo.substanceName, halfLife: 0)
                    let model   = CompartmentalModel(nuclides: [nuclide], compartments: [], connections: [])
                    let newDoc  = ModelDocument(
                        id:    ctx.environment.newId(),
                        name:  name.trimmingCharacters(in: .whitespaces).isEmpty ? ctx.environment.localized(L.Resource.Home.untitled) : name,
                        field: field,
                        model: model
                    )
                    return .write(.save(newDoc)) <> .just(.newDocumentReady(newDoc))
                }

            case .newDocumentReady(let newDoc):
                return .reduce {
                    $0.isCreationSheetOpen = false
                    $0.documents = .loaded([newDoc] + ($0.documents.loadedOrPrevious ?? []))
                }
                .produce { _ in .just(.edit(document: newDoc)) }

            case .importXML(let data):
                return .reduce { $0.filePicker = .loaded(); $0.documents = $0.documents.startLoading() }
                    .produce { ctx in
                        .just(
                            .importResult(
                                ctx.environment.xmlDecoder
                                    .dataDecoder(for: IpenXmlModel.self)(data)
                                    .map { xmlModel -> ModelDocument in
                                        let model = xmlModel.toCompartmentalModel()
                                        return ModelDocument(
                                            id:          ctx.environment.newId(),
                                            name:        xmlModel.modelo?.name ?? ctx.environment.localized(L.Resource.Home.importedModel),
                                            description: xmlModel.modelo?.description ?? "",
                                            model:       model,
                                            visuals:     Self.visuals(from: xmlModel, model: model)
                                        )
                                    }
                            )
                        )
                    }

            case .importJSON(let data):
                return .reduce { $0.filePicker = .loaded(); $0.documents = $0.documents.startLoading() }
                    .produce { ctx in
                        // A document of its own: with the file's id it would be written over the one that has it here.
                        .just(
                            .importResult(
                                ctx.environment.jsonDecoder
                                    .dataDecoder(for: ModelDocument.self)(data)
                                    .map { $0.copied(as: ctx.environment.newId()) }
                            )
                        )
                    }

            case .importCSV(let data):
                return .reduce { $0.filePicker = .loaded(); $0.documents = $0.documents.startLoading() }
                    .produce { ctx in
                        let result = parseCSVRateMatrix(data: data)
                            .map { model in model.asModelDocument(id: ctx.environment.newId(), name: ctx.environment.localized(L.Resource.Home.importedCsvModel)) }
                            .mapError { err in
                                DecodingError.dataCorrupted(
                                    DecodingError.Context(codingPath: [], debugDescription: err.localizedDescription)
                                )
                            }
                        return .just(.importResult(result))
                    }

            case let .importResult(result):
                return .reduce { state in
                    state.filePicker = .idle
                    let previous = state.documents.loadedOrPrevious ?? []
                    state.documents = state.documents.applying(result.map { previous + [$0] })
                }
                .produce { _ in
                    switch result {
                    case let .success(doc): .write(.save(doc))
                    case .failure: .empty
                    }
                }

            case .saveDocument(let doc):
                return .reduce { state in
                    // The list is held also while an import runs, and after one that failed.
                    let held = state.documents.loadedOrPrevious ?? []
                    state.documents = held.contains { $0.id == doc.id }
                        ? state.documents.map([ModelDocument].ix(id: doc.id).over(const(doc)))
                        : .loaded(held + [doc])
                }
                .produce { _ in .write(.save(doc)) }

            case .unsavedChanged(let ids):
                return .reduce { $0.unsaved = ids }

            case .retrySaving:
                let held = context.stateBefore?.documents.loadedOrPrevious ?? []
                let writes = (context.stateBefore?.unsaved ?? []).map { id in
                    // One that's gone from the list is one whose deletion failed.
                    held.first { $0.id == id }.map(DocumentWrite.save) ?? .delete(id)
                }
                return .produce { _ in writes.map(Effect.write).reduce(Effect.empty, <>) }

            case .duplicateDocument(let id):
                return duplicateConsequence(id: id, context: context)

            case .deleteDocument(let id):
                return .reduce { $0.documents = $0.documents.map { $0.filter(\.id >>> notEquals(id)) } }
                .produce { _ in .write(.delete(id)) }

            case .insertDocument(let doc):
                return .reduce { state in
                    state.documents = .loaded((state.documents.loadedOrPrevious ?? []) + [doc])
                }

            case .seedsReady(let seeds):
                return .reduce { $0.documents = .loaded(seeds) }
                    .produce { _ in .save(seeds) }

            case .restoreSampleModels:
                // Nothing is missing for certain while the saved models are unread.
                guard context.stateBefore?.loadFailure == nil else { return .doNothing }
                // Which samples are missing is decided against the documents as they are when the
                // restore runs, in `.sampleModelsRestored`.
                return .produce { ctx in
                    .just(.sampleModelsRestored(SeedDocuments.samples(idFor: ctx.environment.seedId).map { $0.localized { ctx.environment.localized(L.Resource.domain($0)) } }))
                }

            case .sampleModelsRestored(let samples):
                let present = Set((context.stateBefore?.documents.loadedOrPrevious ?? []).map(\.id))
                let unreadable = context.stateBefore?.unreadable ?? []
                // A sample whose file couldn't be read isn't missing: the original would be written over it.
                let missing = samples.filter { !present.contains($0.id) && !unreadable.contains($0.id.uuidString) }
                return .reduce { state in
                    state.documents = .loaded((state.documents.loadedOrPrevious ?? []) + missing)
                    state.isCreationSheetOpen = false
                }
                .produce { _ in .save(missing) }

            case .edit, .calculate:
                return .doNothing
            }
        }
        .supervise { _ in Reader { [.documentWrites($0)] } }
    }

    #if canImport(SwiftUI)
    public typealias Content = HomeView
    #endif

    // MARK: - Private helpers

    @MainActor
    private static func duplicateConsequence(
        id: ModelDocument.ID,
        context: PreReducerContext<State>
    ) -> Reaction<Action, State, Environment> {
        guard let original = (context.stateBefore ?? State()).documents.loadedOrPrevious?.first(where: { $0.id == id }) else {
            return .reduce { _ in }
        }
        return .produce { ctx in
            let copy = original.copied(as: ctx.environment.newId(), named: ctx.environment.localized(L.Resource.Home.copyOf(original.name)))
            return .write(.save(copy)) <> .just(.insertDocument(copy))
        }
    }

    // MARK: - Visual layout helpers

    /// Builds `CompartmentVisuals` for an imported IPEN XML model.
    ///
    /// **Strategy (in priority order):**
    /// 1. If every compartment has `PosLeft`/`PosTop` data, use those CBT
    ///    pixel coordinates scaled to the 900×620 canvas. This preserves the
    ///    original topology layout designed by the model author.
    /// 2. Fallback: circular layout with radius 165 — small enough that the
    ///    full circle fits inside the iPhone's default visible canvas window
    ///    (canvas x ∈ [255, 645] at scale=1, offset=0).
    private static func visuals(
        from xmlModel: IpenXmlModel,
        model: CompartmentalModel
    ) -> [String: CompartmentVisuals] {
        let tints = CompartmentTint.allCases

        // Collect raw CBT centre-points for every compartment that has position data.
        let rawPos: [Int: (x: Double, y: Double)] = xmlModel.compartments.reduce(into: [:]) { d, c in
            guard let left = c.posLeft, let top = c.posTop else { return }
            let cx = Double(left) + Double(c.posWidth  ?? 100) * 0.5
            let cy = Double(top)  + Double(c.posHeight ?? 50)  * 0.5
            d[c.number] = (cx, cy)
        }

        let margin = 50.0   // canvas-unit padding on each side
        let canvasW = 900.0, canvasH = 620.0

        var xmlPos: [Int: (x: Double, y: Double)] = [:]
        if rawPos.count == xmlModel.compartments.count {
            // Normalise from actual data bounds → fit everything inside the canvas.
            let xs = rawPos.values.map(\.x), ys = rawPos.values.map(\.y)
            let minX = xs.min() ?? 0, maxX = xs.max() ?? 1
            let minY = ys.min() ?? 0, maxY = ys.max() ?? 1
            let rangeX = max(maxX - minX, 1), rangeY = max(maxY - minY, 1)
            // Uniform scale so relative positions are preserved (no distortion).
            let scale = min((canvasW - 2 * margin) / rangeX,
                            (canvasH - 2 * margin) / rangeY)
            // Center the scaled model in the canvas.
            let offsetX = (canvasW - rangeX * scale) / 2
            let offsetY = (canvasH - rangeY * scale) / 2
            for (number, p) in rawPos {
                xmlPos[number] = ((p.x - minX) * scale + offsetX,
                                  (p.y - minY) * scale + offsetY)
            }
        }

        let useXML = xmlPos.count == xmlModel.compartments.count
        let cx = 450.0, cy = 310.0, radius = 165.0
        return Dictionary(uniqueKeysWithValues: model.compartments.enumerated().map { idx, comp in
            let pos: (Double, Double)
            if useXML, let n = Int(comp.id), let p = xmlPos[n] {
                pos = p
            } else {
                let angle = 2 * .pi * Double(idx) / Double(max(model.compartments.count, 1)) - .pi / 2
                pos = (cx + radius * cos(angle), cy + radius * sin(angle))
            }
            return (comp.id, CompartmentVisuals(x: pos.0, y: pos.1, tint: tints[idx % tints.count]))
        })
    }
}
