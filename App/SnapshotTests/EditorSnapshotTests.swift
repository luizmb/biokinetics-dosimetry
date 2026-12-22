import AppDomain
import Domain
import EditorFeature
import Foundation
import Testing

extension SnapshotTests {
    @Suite("Editor") @MainActor
    struct Editor {
        // MARK: - Baseline states

        @Test func snapshotDefaultDocument() async throws {
            let feature = TestFeature<EditorFeature>(initial: EditorFeature.initialState(with: ()), environment: EditorFeature.Environment.test)
            try await snap(feature, named: "default-document")
        }

        @Test func snapshotValidationDocument() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = .validation
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "validation-document")
        }

        @Test func snapshotWithPanelsHidden() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = .validation
            initial.isLeftPanelVisible = false
            initial.isRightPanelVisible = false
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "panels-hidden", on: [.iPad])
        }

        @Test func snapshotLeftPanelHidden() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = .validation
            initial.isLeftPanelVisible = false
            initial.isRightPanelVisible = true
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "left-panel-hidden", on: [.iPad])
        }

        @Test func snapshotRightPanelHidden() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = .validation
            initial.isLeftPanelVisible = true
            initial.isRightPanelVisible = false
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "right-panel-hidden", on: [.iPad])
        }

        // MARK: - Inspector: compartment selection + tabs

        @Test func snapshotWithCompartmentSelected() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = .validation
            initial.selectedCompartmentId = "A"
            initial.inspectorTab = .details
            initial.isRightPanelVisible = true
            initial.overlayPanel = .inspector
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "compartment-selected")
        }

        @Test func snapshotCompartmentRelationshipsTab() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = .validation
            initial.selectedCompartmentId = "A"
            initial.inspectorTab = .relationships
            initial.isRightPanelVisible = true
            initial.overlayPanel = .inspector
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "compartment-relationships-tab")
        }

        // MARK: - Inspector: link selection + tabs

        @Test func snapshotLinkSelected() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = .validation
            initial.selectedLinkIndex = 0
            initial.inspectorTab = .details
            initial.isRightPanelVisible = true
            initial.overlayPanel = .inspector
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "link-selected")
        }

        @Test func snapshotLinkRelationshipsTab() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = .validation
            initial.selectedLinkIndex = 0
            initial.inspectorTab = .relationships
            initial.isRightPanelVisible = true
            initial.overlayPanel = .inspector
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "link-relationships-tab")
        }

        @Test func snapshotInspectorEmpty() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = .validation
            initial.isRightPanelVisible = true
            initial.overlayPanel = .inspector
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "inspector-empty")
        }

        // MARK: - Canvas overlays

        @Test func snapshotKValuesVisible() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = .validation
            initial.showKValues = true
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "k-values-visible")
        }

        @Test func snapshotNewTransfer() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = .validation
            initial.transferDraft = EditorFeature.TransferDraft(from: "A")
            initial.isRightPanelVisible = true
            initial.overlayPanel = .inspector
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "new-transfer")
        }

        @Test func snapshotContentsPageWithAPick() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = .validation
            initial.modelTab = .contents
            initial.selectedCompartmentId = "A"
            initial.overlayPanel = .modelList
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "contents-page-picked")
        }

        // MARK: - Multi-nuclide document (phase 2)

        @Test func snapshotMultiNuclideDocument() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = Self.multiNuclideDoc
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "multi-nuclide-document")
        }

        @Test func snapshotMultiNuclideCompartmentInspector() async throws {
            var initial = EditorFeature.initialState(with: ())
            initial.document = Self.multiNuclideDoc
            initial.selectedCompartmentId = "k2"
            initial.inspectorTab = .details
            initial.isRightPanelVisible = true
            initial.overlayPanel = .inspector
            let feature = TestFeature<EditorFeature>(initial: initial, environment: EditorFeature.Environment.test)
            try await snap(feature, named: "multi-nuclide-compartment-inspector")
        }

        // MARK: - Fixtures

        private static var multiNuclideDoc: ModelDocument {
            let n1 = Nuclide(id: "n1", name: "I-131",  halfLife: 8.02)
            let n2 = Nuclide(id: "n2", name: "Cs-137", halfLife: 30.17)
            let comps = [
                Compartment(id: "p1", nuclideId: "n1", name: "Plasma",  follow: true, intake: true,  dispose: false, fraction: 1.0),
                Compartment(id: "t1", nuclideId: "n1", name: "Thyroid", follow: true, intake: false, dispose: false, fraction: 0),
                Compartment(id: "b2", nuclideId: "n2", name: "Blood",   follow: true, intake: true,  dispose: false, fraction: 1.0),
                Compartment(id: "k2", nuclideId: "n2", name: "Kidney",  follow: true, intake: false, dispose: false, fraction: 0),
            ]
            let connections = [
                CompartmentConnection(from: "p1", to: "t1", rate: 0.866),
                CompartmentConnection(from: "b2", to: "k2", rate: 0.12),
            ]
            return ModelDocument(
                id: UUID(uuidString: "FFFFFFFF-0000-0000-0000-000000000004")!,
                name: "Multi-Nuclide",
                model: CompartmentalModel(nuclides: [n1, n2], compartments: comps, connections: connections),
                visuals: [
                    "p1": CompartmentVisuals(x: 180, y: 200, tint: .steel),
                    "t1": CompartmentVisuals(x: 380, y: 200, tint: .crimson),
                    "b2": CompartmentVisuals(x: 180, y: 400, tint: .amber),
                    "k2": CompartmentVisuals(x: 380, y: 400, tint: .forest),
                ]
            )
        }
    }
}
