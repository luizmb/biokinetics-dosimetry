/// What a load finds where the models are kept.
public struct StoredDocuments: Sendable, Equatable {
    public var documents: [ModelDocument]
    /// The files that are there and couldn't be read, by name without extension: the document's id. Each holds
    /// someone's model still, so nothing may be written over it.
    public var unreadable: Set<String>

    public init(documents: [ModelDocument], unreadable: Set<String> = []) {
        self.documents = documents
        self.unreadable = unreadable
    }
}
