import AppDomain
import CoreFP
import DataStructure
import ReactiveConcurrency
import Domain
import Foundation
import Localization

// MARK: - World

/// App-level dependencies injected once at startup.
///
/// Features receive a narrow slice via `lift(environment:)` — nothing here leaks
/// concrete third-party types. Live construction lives in `World+Real.swift`.
public struct World: Sendable {
    public let xmlDecoder:  Sendable & DataDecoderFactory
    public let jsonDecoder: Sendable & DataDecoderFactory
    public let newId:        @Sendable () -> UUID
    public let seedId:       @Sendable (String) -> UUID  // stable UUID for a named seed slot
    public let formatDouble: @Sendable (Double, Int) -> String    // (value, decimalPlaces) — locale-aware
    public let number:       NumberCodec                          // editable numbers, read and written alike
    public let formatScientific: @Sendable (Double, Int) -> String  // (value, mantissa decimals) — 1.23e-05
    public let formatInteger:    @Sendable (Int) -> String
    public let formatSignificant: @Sendable (Double) -> String      // up to four significant digits
    public let localized: Localizer                                 // texts in the reader's language
    /// The screen's traits, seeded on subscribe and followed: the app keeps them in state, and views
    /// get what their projection makes of them, never by asking.
    public let deviceTraits: @Sendable () -> Publisher<DeviceTraits, Never>
    public let solver: @Sendable (BiokineticsSimulationPlan, CompartmentalModel) -> Publisher<[[Double]], Error>
    public let saveDocument: @Sendable (ModelDocument) -> Publisher<Void, PersistenceError>
    public let loadAllDocuments: @Sendable () -> Publisher<[ModelDocument], PersistenceError>
    public let deleteDocument: @Sendable (UUID) -> Publisher<Void, PersistenceError>

    public init(
        xmlDecoder:  Sendable & DataDecoderFactory,
        jsonDecoder: Sendable & DataDecoderFactory,
        newId:        @escaping @Sendable () -> UUID,
        seedId:       @escaping @Sendable (String) -> UUID,
        formatDouble: @escaping @Sendable (Double, Int) -> String,
        number:       NumberCodec,
        formatScientific: @escaping @Sendable (Double, Int) -> String,
        formatInteger: @escaping @Sendable (Int) -> String,
        formatSignificant: @escaping @Sendable (Double) -> String,
        localized: @escaping Localizer,
        deviceTraits: @escaping @Sendable () -> Publisher<DeviceTraits, Never>,
        solver: @escaping @Sendable (BiokineticsSimulationPlan, CompartmentalModel) -> Publisher<[[Double]], Error>,
        saveDocument: @escaping @Sendable (ModelDocument) -> Publisher<Void, PersistenceError>,
        loadAllDocuments: @escaping @Sendable () -> Publisher<[ModelDocument], PersistenceError>,
        deleteDocument: @escaping @Sendable (UUID) -> Publisher<Void, PersistenceError>
    ) {
        self.xmlDecoder   = xmlDecoder
        self.jsonDecoder  = jsonDecoder
        self.newId        = newId
        self.seedId       = seedId
        self.formatDouble = formatDouble
        self.number       = number
        self.formatScientific = formatScientific
        self.formatInteger = formatInteger
        self.formatSignificant = formatSignificant
        self.localized = localized
        self.deviceTraits = deviceTraits
        self.solver       = solver
        self.saveDocument = saveDocument
        self.loadAllDocuments = loadAllDocuments
        self.deleteDocument = deleteDocument
    }
}
