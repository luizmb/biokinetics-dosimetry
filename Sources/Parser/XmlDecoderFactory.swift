import DataStructure
import Foundation
import XMLCoder

/// Makes ``DataDecoder``s over `XMLCoder`.
///
/// `XMLDecoder` is a mutable class, so it isn't `Sendable` and a `DataDecoder` can't hold one. This holds how
/// to make it instead: every decode runs on a decoder of its own.
public struct XmlDecoderFactory: DataDecoderFactory, Sendable {
    private let makeDecoder: @Sendable () -> XMLDecoder

    public init(_ makeDecoder: @escaping @Sendable () -> XMLDecoder) {
        self.makeDecoder = makeDecoder
    }

    public func dataDecoder<Output: Decodable & SendableMetatype>(for type: Output.Type) -> DataDecoder<Output> {
        Convert { [makeDecoder] data in
            Result { try makeDecoder().decode(Output.self, from: data) }
                .mapError {
                    $0 as? DecodingError
                        ?? DecodingError.dataCorrupted(.init(
                            codingPath: [],
                            debugDescription: "Unknown XML decoding error: \($0)"
                        ))
                }
        }
    }
}
