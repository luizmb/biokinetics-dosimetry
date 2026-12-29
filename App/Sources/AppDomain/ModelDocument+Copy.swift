import Foundation

public extension ModelDocument {
    /// The same model as a document of its own.
    func copied(as id: UUID, named name: String? = nil) -> ModelDocument {
        ModelDocument(
            id: id,
            name: name ?? self.name,
            description: description,
            field: field,
            model: model,
            variants: variants,
            visuals: visuals,
            backdrop: backdrop
        )
    }
}
