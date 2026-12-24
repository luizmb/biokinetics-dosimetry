/// Errors that can occur during document save/load operations.
public enum PersistenceError: Error, Equatable, Sendable {
    case encodingFailed(String)
    case decodingFailed(String)
    case fileSystemFailed(String)
}
