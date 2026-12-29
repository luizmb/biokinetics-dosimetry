#if canImport(SwiftUI)
import AppDomain
import SwiftRexArchitecture
import SwiftUI
import Localization
import Vitral
import UniformTypeIdentifiers

// MARK: - HomeView (container — thin SwiftRex wrapper)

@BoundTo(HomeFeature.self)
public struct HomeView: View {
    public var body: some View {
        HomeContent(
            cards: viewStore.state.cards.value.loadedOrPrevious ?? [],
            isLoading: viewStore.state.cards.value.is(.loading),
            importErrorMessage: viewStore.state.importErrorMessage,
            isLoadFailed: viewStore.state.isLoadFailed,
            unreadableCount: viewStore.state.unreadableCount,
            isSaveFailed: viewStore.state.isSaveFailed,
            onRetrySaving: { viewStore.dispatch(.retrySaving) },
            onRetryLoading: { viewStore.dispatch(.retryLoading) },
            isFilePickerPresented: viewStore.binding(.state(\.isFilePickerOpen).action(review: { (open: Bool) in open ? .openFilePicker : .filePickerDismissed })),
            isCreationSheetPresented: viewStore.binding(.state(\.isCreationSheetOpen).action(review: { (open: Bool) in open ? .openCreationSheet : .dismissCreationSheet })),
            draftField: viewStore.binding(.state(\.draftField).action(\.setDraftField)),
            draftName:  viewStore.binding(.state(\.draftName).action(\.setDraftName)),
            onOpenFilePicker:   { viewStore.dispatch(.openFilePicker) },
            isCreditsSheetPresented: viewStore.binding(.state(\.isCreditsSheetOpen).action(review: { (open: Bool) in open ? .openCredits : .closeCredits })),
            onOpenCredits: { viewStore.dispatch(.openCredits) },
            onOpenCreationSheet: { viewStore.dispatch(.openCreationSheet) },
            onConfirmNewDocument: { viewStore.dispatch(.newDocument(field: viewStore.state.draftField.value, name: viewStore.state.draftName)) },
            onCancelNewDocument: { viewStore.dispatch(.dismissCreationSheet) },
            restorableSampleCount: viewStore.state.restorableSampleCount,
            onRestoreSampleModels: { viewStore.dispatch(.restoreSampleModels) },
            onEdit:              { viewStore.dispatch(.editDocument($0)) },
            onCalculate:         { viewStore.dispatch(.calculateDocument($0)) },
            onDuplicate:         { viewStore.dispatch(.duplicateDocument($0)) },
            onDelete:            { viewStore.dispatch(.deleteDocument($0)) },
            onImportFile: { ext, data in
                switch ext.lowercased() {
                case "json": viewStore.dispatch(.importJSON(data))
                case "csv":  viewStore.dispatch(.importCSV(data))
                default:     viewStore.dispatch(.importXML(data))
                }
            },
            colorScheme: ColorScheme(isDark: viewStore.state.isDark),
            isCompact: viewStore.state.isCompact
        )
    }
}

// MARK: - HomeContent (pure view — no SwiftRex dependency)

struct HomeContent: View {
    // MARK: Props
    let cards: [HomeFeature.DocumentCard]
    let isLoading: Bool
    let importErrorMessage: String?
    let isLoadFailed: Bool
    let unreadableCount: Int
    let isSaveFailed: Bool
    var onRetrySaving: () -> Void
    var onRetryLoading: () -> Void
    @Binding var isFilePickerPresented: Bool
    @Binding var isCreationSheetPresented: Bool
    @Binding var draftField: ModelField
    @Binding var draftName: String
    var onOpenFilePicker:     () -> Void
    @Binding var isCreditsSheetPresented: Bool
    var onOpenCredits:        () -> Void
    var onOpenCreationSheet:  () -> Void
    var onConfirmNewDocument: () -> Void
    var onCancelNewDocument: () -> Void
    let restorableSampleCount: Int
    var onRestoreSampleModels: () -> Void
    var onEdit:              (ModelDocument) -> Void
    var onCalculate:         (ModelDocument) -> Void
    var onDuplicate:         (ModelDocument.ID) -> Void
    var onDelete:            (ModelDocument.ID) -> Void
    var onImportFile:        (String, Data) -> Void

    /// The screen's appearance and narrowness, from the view state.
    let colorScheme: ColorScheme
    let isCompact: Bool

    var body: some View {
        ZStack {
            // The editor's graph paper, fixed while the cards scroll over it: the glass has lines
            // to bend, and Home and the editor share a look.
            Backdrop()
                .ignoresSafeArea()
            GeometryReader { geo in
                ScrollView(.vertical) {
                    VStack(alignment: .leading, spacing: 0) {
                        if isSaveFailed {
                            Banner(Text(L.Home.saveFailed), style: .error)
                                .trailing {
                                    Button(action: onRetrySaving) { Text(L.Common.tryAgain) }
                                        .buttonStyle(.bordered)
                                }
                                .padding(.horizontal, isCompact ? 16 : 36)
                                .padding(.bottom, 8)
                        }
                        if isLoadFailed {
                            Banner(Text(L.Home.loadFailed), style: .error)
                                .trailing {
                                    Button(action: onRetryLoading) { Text(L.Common.tryAgain) }
                                        .buttonStyle(.bordered)
                                }
                                .padding(.horizontal, isCompact ? 16 : 36)
                                .padding(.bottom, 8)
                        }
                        if unreadableCount > 0 {
                            Banner(Text(L.Home.unreadable(unreadableCount)), style: .warning)
                                .trailing {
                                    Button(action: onRetryLoading) { Text(L.Common.tryAgain) }
                                        .buttonStyle(.bordered)
                                }
                                .padding(.horizontal, isCompact ? 16 : 36)
                                .padding(.bottom, 8)
                        }
                        if let msg = importErrorMessage {
                            Banner(Text(msg), style: .error)
                                .padding(.horizontal, isCompact ? 16 : 36)
                                .padding(.bottom, 8)
                        }
                        contentArea
                    }
                    .frame(width: geo.size.width)   // hard-pin width — no horizontal overflow possible
                }
            }
        }
        .sheet(isPresented: $isCreationSheetPresented) {
            NewDocumentSheet(
                field: $draftField,
                name: $draftName,
                onConfirm: onConfirmNewDocument,
                onCancel: onCancelNewDocument,
                restorableSampleCount: restorableSampleCount,
                onRestoreSampleModels: onRestoreSampleModels,
                colorScheme: colorScheme
            )
        }
        .fileImporter(
            isPresented: $isFilePickerPresented,
            allowedContentTypes: [
                UTType(filenameExtension: "xml")  ?? .data,
                UTType(filenameExtension: "json") ?? .json,
                UTType(filenameExtension: "csv")  ?? .commaSeparatedText,
            ]
        ) { result in
            guard case .success(let url) = result,
                  url.startAccessingSecurityScopedResource(),
                  let data = try? Data(contentsOf: url) else { return }
            let ext = url.pathExtension
            url.stopAccessingSecurityScopedResource()
            onImportFile(ext, data)
        }
        .sheet(isPresented: $isCreditsSheetPresented) {
            CreditsSheet(colorScheme: colorScheme, onDismiss: { isCreditsSheetPresented = false })
        }
        // The system's large title and glass toolbar: the list scrolls under real glass.
        .navigationTitle(L.Home.title)
        .navigationSubtitle(L.Home.subtitle)
        .toolbar {
            ToolbarItem(placement: .barLeading) {
                Button(action: onOpenCredits) { Image(systemName: "info.circle") }
                    .accessibilityLabel(L.Home.about)
            }
            ToolbarItem(placement: .barTrailing) {
                Button(action: onOpenFilePicker) { Label(L.Home.importModel, systemImage: "doc.badge.arrow.up") }
                    .buttonStyle(.glass)
                    .tint(.accentColor)
            }
            ToolbarSpacer(.fixed, placement: .barTrailing)
            ToolbarItem(placement: .barTrailing) {
                // The main action: prominent glass, the rest regular.
                Button(action: onOpenCreationSheet) { Label(L.Home.new, systemImage: "plus") }
                    .buttonStyle(.glassProminent)
                    .tint(.accentColor)
            }
        }
    }

    // MARK: - Content area (grid vs list)

    @ViewBuilder
    private var contentArea: some View {
        let hPad: CGFloat = isCompact ? 16 : 36

        if isCompact {
            compactList.padding(.horizontal, hPad).padding(.bottom, 48)
        } else {
            regularGrid.padding(.horizontal, hPad).padding(.bottom, 48)
        }
    }

    // MARK: - Compact (iPhone-style flat list)

    private var compactList: some View {
        VStack(spacing: 14) {
            newModelBox(big: cards.isEmpty)
            if isLoading {
                loadingSpinner
            } else if !cards.isEmpty {
                // One glass card per model, apart from each other.
                VStack(spacing: 14) {
                    ForEach(cards) { card in
                        Panel(cornerRadius: 22, padding: 0) {
                            HomeListRow(
                                card: card,
                                onEdit:      { onEdit(card.document) },
                                onCalculate: { onCalculate(card.document) },
                                onDuplicate: { onDuplicate(card.id) },
                                onDelete:    { onDelete(card.id) },
                                colorScheme: colorScheme
                            )
                        }
                    }
                }
            }
        }
    }

    // MARK: - Regular (iPad 3-column grid)

    private var regularGrid: some View {
        // Adaptive, top-aligned: two columns on a landscape phone, three on a landscape iPad, and
        // cards of different heights start level.
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 320), spacing: 20, alignment: .top)],
            alignment: .leading,
            spacing: 20
        ) {
            newModelBox(big: false)
            if isLoading {
                loadingSpinnerCard
            } else {
                ForEach(cards) { card in
                    HomeModelCard(
                        card: card,
                        onEdit:      { onEdit(card.document) },
                        onCalculate: { onCalculate(card.document) },
                        onDuplicate: { onDuplicate(card.id) },
                        onDelete:    { onDelete(card.id) }, 
                        colorScheme: colorScheme
                    )
                }
            }
        }
    }

    // MARK: - New model box

    private func newModelBox(big: Bool) -> some View {
        Button(action: onOpenCreationSheet) {
            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6]))
                        .foregroundStyle(.inkFaint)
                        .frame(width: 60, height: 60)
                    Image(systemName: "plus")
                        .font(.system(size: 22, weight: .light))
                        .foregroundStyle(.inkMuted)
                }
                Text(L.Home.newBlankModel)
                    .font(TypeToken.title.weight(.semibold))
                    .foregroundStyle(.inkMuted)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: big ? 220 : 132)
            .background {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(
                        style: StrokeStyle(lineWidth: 2, dash: [6]),
                        antialiased: true
                    )
                    .foregroundStyle(
                        colorScheme == .dark
                            ? Color(ColorToken.fixedWhite.opacity(0.22), scheme: colorScheme)
                            : Color(ColorToken.fixedBlack.opacity(0.20), scheme: colorScheme)
                    )
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        colorScheme == .dark
                            ? Color(ColorToken.fixedWhite.opacity(0.03), scheme: colorScheme)
                            : Color(ColorToken.fixedWhite.opacity(0.28), scheme: colorScheme)
                    )
            }
        }
        .buttonStyle(PlainButtonStyle())
    }

    // MARK: - Loading

    private var loadingSpinner: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(L.Home.loadingDocuments)
                .font(TypeToken.body)
                .foregroundStyle(.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    private var loadingSpinnerCard: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(L.Common.loading)
                .font(TypeToken.detail)
                .foregroundStyle(.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 164)
        .glassSurface(.regular, cornerRadius: Radius.card)
    }
}

// MARK: - HomeListRow (compact flat-list card)

private struct HomeListRow: View {
    let card: HomeFeature.DocumentCard
    var onEdit:      () -> Void
    var onCalculate: () -> Void
    var onDuplicate: () -> Void
    var onDelete:    () -> Void

    /// The screen's appearance, from its parent's view state.
    let colorScheme: ColorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 10) {
                SwatchStack(card.tints.map(\.indicatorToken))
                Spacer()
                if card.halfLife > 0 {
                    HalfLifeTag {
                        (Text(L.domain(card.field.lingo.halfLifeLabel)) + Text(verbatim: " \(card.halfLifeText) ") + Text(L.domain(card.field.units.time.symbol)))
                            .font(TypeToken.detail.weight(.semibold))
                            .foregroundStyle(Color(.inkMuted, scheme: colorScheme))
                            .padding(.horizontal, 11)
                            .frame(height: 26)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 8)

            VStack(alignment: .leading, spacing: 4) {
                Text(card.name)
                    .font(TypeToken.title)
                    .tracking(-0.3)
                if !card.description.isEmpty {
                    Text(card.description)
                        .font(TypeToken.detail)
                        .foregroundStyle(Color(.inkMuted, scheme: colorScheme))
                }
                HStack(spacing: 16) {
                    countStat(systemImage: "square.stack.3d.up", n: card.compartmentCountText)
                    countStat(systemImage: "arrow.triangle.branch", n: card.connectionCountText)
                }
                .padding(.top, 7)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)

            Hairline()

            HStack(spacing: 0) {
                actionBtn(L.Common.edit,      systemImage: "pencil",           accent: true,  action: onEdit)
                Hairline(.vertical).frame(height: 26)
                actionBtn(L.Calc.calculate, systemImage: "waveform.path.ecg", accent: true,  action: onCalculate)
                Hairline(.vertical).frame(height: 26)
                actionBtn(L.Common.duplicate, systemImage: "doc.on.doc", iconOnly: true, accent: false, action: onDuplicate)
                    .frame(width: 52)
                Hairline(.vertical).frame(height: 26)
                actionBtn(L.Common.delete, systemImage: "trash", iconOnly: true, accent: false, danger: true, action: onDelete)
                    .frame(width: 52)
            }
        }
    }

    /// - Parameter label: what the button does: written next to the icon, or only read by VoiceOver for an icon alone.
    private func actionBtn(
        _ label: LocalizedStringKey,
        systemImage: String,
        iconOnly: Bool = false,
        accent: Bool,
        danger: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(TypeToken.detail.weight(.medium))
                if !iconOnly { Text(label).font(TypeToken.bodyStrong).lineLimit(1).minimumScaleFactor(0.8) }
            }
            .foregroundStyle(danger
                             ? Color(.danger, scheme: colorScheme)
                             : Color(.accent, scheme: colorScheme))
            .frame(maxWidth: iconOnly ? nil : .infinity)
            .frame(height: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(Text(label))
    }

    private func countStat(systemImage: String, n: String) -> some View {
        Label { Text(verbatim: n) } icon: { Image(systemName: systemImage) }
            .font(TypeToken.detail)
            .foregroundStyle(Color(.inkFaint, scheme: colorScheme))
    }
}

// MARK: - HomeModelCard (iPad grid card)

private struct HomeModelCard: View {
    let card: HomeFeature.DocumentCard
    var onEdit:      () -> Void
    var onCalculate: () -> Void
    var onDuplicate: () -> Void
    var onDelete:    () -> Void

    /// The screen's appearance, from its parent's view state.
    let colorScheme: ColorScheme

    var body: some View {
        Panel(cornerRadius: 20, padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                // Swatches + half-life
                HStack {
                    SwatchStack(card.tints.map(\.indicatorToken))
                    Spacer()
                    if card.halfLife > 0 {
                        HalfLifeTag {
                            (Text(L.domain(card.field.lingo.halfLifeLabel)) + Text(verbatim: " \(card.halfLifeText) ") + Text(L.domain(card.field.units.time.symbol)))
                                .font(TypeToken.detail.weight(.semibold))
                                .foregroundStyle(Color(.inkMuted, scheme: colorScheme))
                                .padding(.horizontal, 11)
                                .frame(height: 26)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)

                // Name + description + counts
                VStack(alignment: .leading, spacing: 4) {
                    Text(card.name)
                        .font(TypeToken.title)
                        .tracking(-0.3)
                    if !card.description.isEmpty {
                        Text(card.description)
                            .font(TypeToken.detail)
                            .foregroundStyle(Color(.inkMuted, scheme: colorScheme))
                            .lineLimit(4)
                    }
                    HStack(spacing: 16) {
                        Label { Text(verbatim: card.compartmentCountText) } icon: { Image(systemName: "square.stack.3d.up") }
                        Label { Text(verbatim: card.connectionCountText) } icon: { Image(systemName: "arrow.triangle.branch") }
                    }
                    .font(TypeToken.detail)
                    .foregroundStyle(Color(.inkFaint, scheme: colorScheme))
                    .padding(.top, 8)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                Hairline()

                // Action row
                HStack(spacing: 0) {
                    gridActionBtn(L.Common.edit,      systemImage: "pencil",            action: onEdit)
                    Hairline(.vertical).frame(height: 26)
                    gridActionBtn(L.Calc.calculate, systemImage: "waveform.path.ecg", action: onCalculate)
                    Hairline(.vertical).frame(height: 26)
                    gridActionBtn(L.Common.duplicate, systemImage: "doc.on.doc", iconOnly: true, action: onDuplicate)
                        .frame(width: 48)
                    Hairline(.vertical).frame(height: 26)
                    gridActionBtn(L.Common.delete, systemImage: "trash", iconOnly: true, danger: true, action: onDelete)
                        .frame(width: 48)
                }
            }
        }
    }

    /// - Parameter label: what the button does: written next to the icon, or only read by VoiceOver for an icon alone.
    private func gridActionBtn(
        _ label: LocalizedStringKey,
        systemImage: String,
        iconOnly: Bool = false,
        danger: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: systemImage).font(TypeToken.detail.weight(.medium))
                if !iconOnly {
                    Text(label).font(TypeToken.detail.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .foregroundStyle(danger
                             ? Color(.danger, scheme: colorScheme)
                             : Color(.accent, scheme: colorScheme))
            .frame(maxWidth: iconOnly ? nil : .infinity)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(Text(label))
    }
}

// MARK: - HalfLifeTag

/// A quiet capsule for a value inside a glass card: glass on glass muddies both.
private struct HalfLifeTag<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content.background(Capsule().fill(.quaternary.opacity(0.5)))
    }
}

// MARK: - Toolbar placements

private extension ToolbarItemPlacement {
    /// The bar's leading / trailing edge on iOS; the package's macOS build (tests) takes the
    /// nearest equivalent.
    static var barLeading: ToolbarItemPlacement {
        #if os(iOS)
            .topBarLeading
        #else
            .navigation
        #endif
    }

    static var barTrailing: ToolbarItemPlacement {
        #if os(iOS)
            .topBarTrailing
        #else
            .primaryAction
        #endif
    }
}
#endif
