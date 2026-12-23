/// DEBUG-only mock factories for `HomeModule.Environment`.
///
/// Use these in unit tests and SwiftUI previews instead of inline
/// `DataDecoderFactory` implementations.
#if DEBUG
import AppDomain
import DataStructure // DataDecoderFactory, DataDecoder, Convert
import Foundation // DecodingError
import Localization
import Parser     // IpenXmlModel

// MARK: - Public factories

public extension HomeModule.Environment {

    /// Succeeds for every XML import, producing a document from the given
    /// `IpenXmlModel` fixture (ignoring the actual imported data).
    ///
    /// Use in tests or previews that need to observe a successful import result
    /// without providing real XML bytes.
    static func alwaysSucceed(importing model: IpenXmlModel) -> HomeModule.Environment {
        HomeModule.Environment(
            xmlDecoder:  AlwaysSucceedsFactory(model: model),
            jsonDecoder: AlwaysFailsFactory(),
            newId:       { mockID },
            seedId:      { _ in mockID },
            formatDouble: { v, dp in String(format: "%.\(dp)f", v) },
            formatInteger: { String($0) },
            localized: L.localizer(Locale(identifier: "en"))
        )
    }

    static var alwaysSucceed: HomeModule.Environment {
        alwaysSucceed(importing: IpenXmlModel(compartments: [], connections: []))
    }

    static var alwaysFails: HomeModule.Environment {
        HomeModule.Environment(
            xmlDecoder:  AlwaysFailsFactory(),
            jsonDecoder: AlwaysFailsFactory(),
            newId:       { mockID },
            seedId:      { _ in mockID },
            formatDouble: { v, dp in String(format: "%.\(dp)f", v) },
            formatInteger: { String($0) },
            localized: L.localizer(Locale(identifier: "en"))
        )
    }

    static func fails(error: DecodingError) -> HomeModule.Environment {
        HomeModule.Environment(
            xmlDecoder:  AlwaysFailsFactory(error: error),
            jsonDecoder: AlwaysFailsFactory(error: error),
            newId:       { mockID },
            seedId:      { _ in mockID },
            formatDouble: { v, dp in String(format: "%.\(dp)f", v) },
            formatInteger: { String($0) },
            localized: L.localizer(Locale(identifier: "en"))
        )
    }
}

// MARK: - Private helpers

/// The mocks' identity: one, made from bytes. A mock that makes documents makes them all with it.
private let mockID = UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x42))

private struct AlwaysFailsFactory: DataDecoderFactory, Sendable {
    var error: DecodingError = .dataCorrupted(.init(codingPath: [], debugDescription: "mock failure"))

    func dataDecoder<Output: Decodable & SendableMetatype>(for type: Output.Type) -> DataDecoder<Output> {
        Convert { _ in .failure(error) }
    }
}

/// A `DataDecoderFactory` that returns a pre-built model for any decode request.
///
/// The conditional cast (`model as? Output`) succeeds when the behaviour requests
/// `IpenXmlModel` (the type `HomeFeature.behavior()` always uses). For any other
/// type it falls back to a `dataCorrupted` failure, keeping the mock safe even if
/// the behaviour changes.
private struct AlwaysSucceedsFactory<Model: Decodable & Sendable>: DataDecoderFactory, Sendable {
    let model: Model

    func dataDecoder<Output: Decodable & SendableMetatype>(for type: Output.Type) -> DataDecoder<Output> {
        Convert { [model] _ in
            (model as? Output).map(Result.success) ?? .failure(.dataCorrupted(.init(
                codingPath: [],
                debugDescription: "AlwaysSucceedsFactory: unexpected decode type '\(Output.self)'"
            )))
        }
    }
}

#endif
