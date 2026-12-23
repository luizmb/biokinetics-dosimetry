#if canImport(SwiftUI)
import AppDomain
import Domain
import SwiftRex
import SwiftRexArchitecture
import SwiftUI
import Localization
import Vitral

// MARK: - EditorRoot

/// Keeps the editor's two view stores: the panels', and the canvas's.
struct EditorRoot: View {
    @OwnedStore var panels: ViewStore<EditorFeature.ViewAction, EditorFeature.ViewState>
    @OwnedStore var canvas: ViewStore<EditorFeature.ViewAction, EditorFeature.CanvasState>

    init(
        panels: @autoclosure @escaping () -> ViewStore<EditorFeature.ViewAction, EditorFeature.ViewState>,
        canvas: @autoclosure @escaping () -> ViewStore<EditorFeature.ViewAction, EditorFeature.CanvasState>
    ) {
        _panels = OwnedStore(wrappedValue: panels())
        _canvas = OwnedStore(wrappedValue: canvas())
    }

    var body: some View { EditorView(canvas: canvas, viewStore: panels) }
}

// MARK: - EditorView (container)

/// The editor's shell: the backdrop, the workspace and the toolbar. It reads only those; the canvas
/// and each panel are containers of their own, so a change redraws only the one that shows it.
@BoundTo(EditorFeature.self)
struct EditorView: View {
    let canvas: ViewStore<EditorFeature.ViewAction, EditorFeature.CanvasState>

    var body: some View {
        EditorContent(
            documentName: viewStore.state.documentName,
            resolvedBackdrop: viewStore.state.resolvedBackdrop.value,
            layout: viewStore.state.layout.value,
            isModelListOpen: Binding(
                get: { viewStore.state.isModelListOpen },
                set: { viewStore.dispatch(.setPanel(.modelList, isOpen: $0)) }
            ),
            isInspectorOpen: Binding(
                get: { viewStore.state.isInspectorOpen },
                set: { viewStore.dispatch(.setPanel(.inspector, isOpen: $0)) }
            ),
            validationIssues: viewStore.state.validationIssues.value,
            validationIssueCountText: viewStore.state.validationIssueCountText,
            canvas: EditorCanvas(viewStore: canvas),
            modelList: EditorModelList(viewStore: viewStore),
            inspector: EditorInspector(viewStore: viewStore)
        )
        .inlineNavigationTitle()
    }
}

// MARK: - EditorCanvas (container)

/// The only view that follows the fingers. It draws everything its state holds, so it reads it whole.
private struct EditorCanvas: View {
    let viewStore: ViewStore<EditorFeature.ViewAction, EditorFeature.CanvasState>

    var body: some View {
        CompartmentCanvasView(
            state: viewStore.state.value,
            onSelectCompartment: { viewStore.dispatch(.selectCompartment($0)) },
            onSelectLink: { viewStore.dispatch(.selectLink($0)) },
            onMoveCompartment: { viewStore.dispatch(.moveCompartment(id: $0, x: $1, y: $2)) },
            onBeginCompartmentDrag: { viewStore.dispatch(.beginCompartmentDrag(id: $0, x: $1, y: $2)) },
            onEndCompartmentDrag: { viewStore.dispatch(.endCompartmentDrag) },
            onCanvasTouches: { viewStore.dispatch(.canvasTouchesChanged($0)) },
            onEndCanvasTouches: { viewStore.dispatch(.canvasTouchesEnded) },
            onSetCanvasTransform: { viewStore.dispatch(.setCanvasTransform(offsetX: $0, offsetY: $1, scale: $2)) }
        )
    }
}

// MARK: - Model panel (containers)

/// The document's settings, and what the model is made of: two pages, one panel.
@BoundTo(EditorFeature.self)
private struct EditorModelList: View {
    var body: some View {
        SegmentedPages(
            selection: Binding(
                get: { viewStore.state.modelTab.value },
                set: { viewStore.dispatch(.setModelTab($0)) }
            ),
            showsTitles: true
        ) { tab in
            switch tab {
            case .document: EditorDocument(viewStore: viewStore)
            case .contents: EditorContents(viewStore: viewStore)
            }
        }
    }
}

@BoundTo(EditorFeature.self)
private struct EditorDocument: View {
    var body: some View {
        EditorDocumentPage(
            documentName: Binding(
                get: { viewStore.state.documentName },
                set: { viewStore.dispatch(.renameDocument($0)) }
            ),
            documentDescription: Binding(
                get: { viewStore.state.documentDescription },
                set: { viewStore.dispatch(.updateDescription($0)) }
            ),
            field: Binding(
                get: { viewStore.state.field.value },
                set: { viewStore.dispatch(.updateField($0)) }
            ),
            backdrop: Binding(
                get: { viewStore.state.backdrop.value },
                set: { viewStore.dispatch(.updateBackdrop($0)) }
            ),
            showKValues: Binding(
                get: { viewStore.state.showKValues },
                set: { if $0 != viewStore.state.showKValues { viewStore.dispatch(.toggleKValues) } }
            ),
            lingo: viewStore.state.lingo.value,
            units: viewStore.state.units.value,
            words: viewStore.state.words.value,
            newVariantName: viewStore.state.newVariantName,
            nuclideBindings: nuclideBindings,
            validationIssues: viewStore.state.validationIssues.value,
            validationIssueTexts: viewStore.state.validationIssueTexts.value,
            onAddNuclide: { viewStore.dispatch(.addNuclide) },
            onDeleteNuclide: { viewStore.dispatch(.deleteNuclide(id: $0)) },
            onAddVariant: { viewStore.dispatch(.addVariant(name: $0)) },
            onDeleteVariant: { viewStore.dispatch(.deleteVariant(name: $0)) },
            onSelectEditingVariant: { viewStore.dispatch(.selectEditingVariant($0)) },
            onBeginVariantRename: { viewStore.dispatch(.beginVariantRename($0)) },
            onCommitVariantRename: { viewStore.dispatch(.commitVariantRename) },
            onCancelVariantRename: { viewStore.dispatch(.cancelVariantRename) },
            variants: viewStore.state.variants.value,
            editingVariant: viewStore.state.editingVariant,
            renamingVariant: viewStore.state.renamingVariant,
            variantRenameDraft: viewStore.binding(.state(\.variantRenameDraft).action(\.setVariantRenameDraft)),
            colorScheme: ColorScheme(isDark: viewStore.state.isDark),
            onEndNumberEditing: { viewStore.dispatch(.endNumberEditing) }
        )
    }

    /// One entry per nuclide in the document.
    private var nuclideBindings: [NuclideEditBinding] {
        viewStore.state.nuclides.value.map { n in
            NuclideEditBinding(
                id: n.id,
                name: Binding(
                    get: { viewStore.state.nuclides.value.first { $0.id == n.id }?.name ?? "" },
                    set: { viewStore.dispatch(.updateNuclideName(id: n.id, name: $0)) }
                ),
                halfLife: Binding(
                    get: { viewStore.state.nuclides.value.first { $0.id == n.id }?.halfLife ?? 0 },
                    set: { viewStore.dispatch(.updateNuclideHalfLife(id: n.id, halfLife: $0)) }
                ),
                halfLifeText: Binding(
                    get: { viewStore.state.nuclides.value.first { $0.id == n.id }?.halfLifeInputText ?? "" },
                    set: { viewStore.dispatch(.typeNumber(.halfLife(nuclide: n.id), $0)) }
                ),
                canDelete: n.canDelete,
                compartmentCount: n.compartmentCount
            )
        }
    }
}

@BoundTo(EditorFeature.self)
private struct EditorContents: View {
    var body: some View {
        EditorModelListPanel(
            lingo: viewStore.state.lingo.value,
            units: viewStore.state.units.value,
            nuclides: viewStore.state.nuclides.value,
            compartments: viewStore.state.compartments.value,
            links: viewStore.state.links.value,
            selectedCompartmentId: viewStore.state.selectedCompartmentId,
            selectedLinkIndex: viewStore.state.selectedLinkIndex,
            onSelectCompartment: { viewStore.dispatch(.selectCompartment($0)) },
            onSelectLink: { viewStore.dispatch(.selectLink($0)) },
            onEditCompartment: { viewStore.dispatch(.editCompartment($0)) },
            onEditLink: { viewStore.dispatch(.editLink($0)) },
            onDeleteCompartment: { viewStore.dispatch(.deleteCompartment(id: $0)) },
            onDeleteLink: { viewStore.dispatch(.deleteLink(index: $0)) },
            onAddCompartment: { viewStore.dispatch(.addCompartment) },
            onAddTransfer: { viewStore.dispatch(.beginTransfer(from: nil, to: nil)) },
            colorScheme: ColorScheme(isDark: viewStore.state.isDark)
        )
    }
}

// MARK: - Inspector (container)

@BoundTo(EditorFeature.self)
private struct EditorInspector: View {
    var body: some View {
        EditorInspectorPanel(
            lingo: viewStore.state.lingo.value,
            units: viewStore.state.units.value,
            words: viewStore.state.words.value,
            nuclides: viewStore.state.nuclides.value,
            compartments: viewStore.state.compartments.value,
            links: viewStore.state.links.value,
            selectedCompartmentId: viewStore.state.selectedCompartmentId,
            selectedLinkIndex: viewStore.state.selectedLinkIndex,
            transferDraft: viewStore.state.transferDraft.value,
            inspectorTab: Binding(
                get: { viewStore.state.inspectorTab.value },
                set: { viewStore.dispatch(.setInspectorTab($0)) }
            ),
            compartmentBindings: compartmentBindings,
            linkBindings: linkBindings,
            onEditCompartment: { viewStore.dispatch(.editCompartment($0)) },
            onEditLink: { viewStore.dispatch(.editLink($0)) },
            onBeginTransfer: { viewStore.dispatch(.beginTransfer(from: $0, to: $1)) },
            onSetTransferFrom: { viewStore.dispatch(.setTransferFrom($0)) },
            onSetTransferTo: { viewStore.dispatch(.setTransferTo($0)) },
            onCreateTransfer: { viewStore.dispatch(.createTransfer) },
            onCancelTransfer: { viewStore.dispatch(.cancelTransfer) },
            onDeleteSelected: deleteSelected,
            colorScheme: ColorScheme(isDark: viewStore.state.isDark),
            onEndNumberEditing: { viewStore.dispatch(.endNumberEditing) }
        )
    }

    private func deleteSelected() {
        if let id = viewStore.state.selectedCompartmentId {
            viewStore.dispatch(.deleteCompartment(id: id))
        } else if let index = viewStore.state.selectedLinkIndex {
            viewStore.dispatch(.deleteLink(index: index))
        }
    }

    /// `nil` when no compartment is selected.
    private var compartmentBindings: CompartmentFieldBindings? {
        viewStore.state.selectedCompartmentId.flatMap { id in
            guard viewStore.state.compartments.value.contains(where: { $0.id == id }) else { return nil }
            let isMultiNuclide = viewStore.state.nuclides.value.count > 1
            return CompartmentFieldBindings(
                name: Binding(
                    get: { viewStore.state.compartments.value.first { $0.id == id }?.name ?? "" },
                    set: { viewStore.dispatch(.updateCompartmentName(id: id, name: $0)) }
                ),
                tint: Binding(
                    get: { viewStore.state.compartments.value.first { $0.id == id }?.tint ?? .steel },
                    set: { viewStore.dispatch(.updateCompartmentTint(id: id, tint: $0)) }
                ),
                follow: Binding(
                    get: { viewStore.state.compartments.value.first { $0.id == id }?.follow ?? false },
                    set: { viewStore.dispatch(.updateCompartmentFollow(id: id, value: $0)) }
                ),
                dispose: Binding(
                    get: { viewStore.state.compartments.value.first { $0.id == id }?.dispose ?? false },
                    set: { viewStore.dispatch(.updateCompartmentDispose(id: id, value: $0)) }
                ),
                intake: Binding(
                    get: { viewStore.state.compartments.value.first { $0.id == id }?.intake ?? false },
                    set: { viewStore.dispatch(.updateCompartmentIntake(id: id, value: $0)) }
                ),
                fractionText: Binding(
                    get: { viewStore.state.compartments.value.first { $0.id == id }?.fractionInputText ?? "" },
                    set: { viewStore.dispatch(.typeNumber(.fraction(compartment: id), $0)) }
                ),
                nuclideId: Binding(
                    get: { viewStore.state.compartments.value.first { $0.id == id }?.nuclideId ?? "" },
                    set: { if isMultiNuclide { viewStore.dispatch(.setCompartmentNuclide(compartmentId: id, nuclideId: $0)) } }
                )
            )
        }
    }

    /// `nil` when no link is selected.
    private var linkBindings: LinkFieldBindings? {
        viewStore.state.selectedLinkIndex.flatMap { idx in
            guard viewStore.state.links.value.contains(where: { $0.id == idx }) else { return nil }
            return LinkFieldBindings(
                rateText: Binding(
                    get: { viewStore.state.links.value.first { $0.id == idx }?.rateInputText ?? "" },
                    set: { viewStore.dispatch(.typeNumber(.rate(link: idx), $0)) }
                )
            )
        }
    }
}

// MARK: - EditorContent (pure view)

struct EditorContent<Canvas: View, ModelList: View, Inspector: View>: View {
    let documentName: String
    let resolvedBackdrop: EditorBackdrop
    /// How the panels show: from the view state, which reads it off the screen's traits.
    let layout: EditorFeature.EditorLayout
    var isModelListOpen: Binding<Bool>
    var isInspectorOpen: Binding<Bool>
    let validationIssues: [CompartmentalModel.ValidationIssue]
    /// How many issues there are, written where the view state is made.
    let validationIssueCountText: String
    let canvas: Canvas
    let modelList: ModelList
    let inspector: Inspector

    var body: some View {
        ZStack {
            // Graph paper is the canvas's own, sliding with it; any other backdrop sits behind.
            if resolvedBackdrop != .graphPaper { Backdrop(resolvedBackdrop.style) } else { Backdrop() }
            // The panels as the screen allows: beside the canvas on a pad, over it one at a time on
            // a phone on its side, in a sheet on a phone held upright. Told, never measured.
            Workspace(mode: layout.workspaceMode, exclusive: layout != .docked, closeLabel: L.Common.close) {
                canvasArea
            }
            .leading(isPresented: isModelListOpen) { modelList }
            .trailing(isPresented: isInspectorOpen) { inspector }
        }
        .navigationTitle(documentName)
        .toolbar { toolbarItems }
        .workspaceToolbar(
            leading: (isPresented: isModelListOpen, label: L.Common.model),
            trailing: (isPresented: isInspectorOpen, label: L.Common.inspector)
        )
    }

    // MARK: - Canvas area

    private var canvasArea: some View {
        ZStack(alignment: .top) {
            // Edge to edge: the navigation bar is glass over the canvas, not a bar over a flat
            // background.
            canvas
                .ignoresSafeArea()
            // A soft fade where the canvas runs under the navigation bar and the home indicator.
            EdgeFade(.top)
            EdgeFade(.bottom)
        }
    }

    // MARK: - Toolbar items

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        ToolbarItem(placement: .platformNavigationLeading) {
            if !validationIssues.isEmpty {
                let errorCount = validationIssues.filter { $0.severity == .error }.count
                let tint: Color = errorCount > 0 ? .orange : .yellow
                Label { Text(verbatim: validationIssueCountText) } icon: { Image(systemName: "exclamationmark.triangle.fill") }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(tint.opacity(0.12), in: Capsule())
            }
        }
    }
}

extension EditorFeature.EditorLayout {
    /// The workspace's way of showing the same thing.
    var workspaceMode: WorkspaceMode {
        switch self {
        case .docked: .docked
        case .floating: .floating
        case .sheets: .sheet
        }
    }
}

/// The model panel's pages, as their segments show them.
extension EditorFeature.ModelTab: PageKind {
    public var icon: Image {
        switch self {
        case .document: Image(systemName: "doc.text")
        case .contents: Image(systemName: "list.bullet")
        }
    }

    public var title: LocalizedStringKey {
        switch self {
        case .document: L.Common.document
        case .contents: L.Common.model
        }
    }
}
#endif
