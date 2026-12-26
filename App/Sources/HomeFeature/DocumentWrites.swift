import AppDomain
import CoreFP
import CoreFPOperators
import DataStructure
import Foundation
import ReactiveConcurrency
import SwiftRex

/// A change to the stored documents.
enum DocumentWrite: Hashable, Sendable {
    case save(ModelDocument)
    case delete(UUID)

    var document: UUID {
        switch self {
        case let .save(document): document.id
        case let .delete(id): id
        }
    }
}

private enum DocumentWritesID: Hashable, Sendable { case channel }

extension Effect where Action == HomeModule.Action {
    /// Queues a write behind the ones already asked for.
    static func write(_ write: DocumentWrite) -> Self {
        .broadcast(write, channel: DocumentWritesID.channel)
    }

    static func save(_ documents: [ModelDocument]) -> Self {
        documents.map(DocumentWrite.save >>> Self.write).reduce(Self.empty, <>)
    }
}

extension Channel where Action == HomeModule.Action {
    /// The one place documents are written, open for as long as Home is.
    ///
    /// Writes run one at a time, in the order they were dispatched: `flatMap` starts the next when the last has
    /// ended. As separate effects they could overlap, and an older save land on a newer one, or bring back a
    /// document deleted right after it. The next one runs also after one that fails, and Home is told which documents
    /// are not on disk as it has them whenever that changes: those whose last write failed.
    static func documentWrites(_ environment: HomeModule.Environment) -> Self {
        Channel(id: DocumentWritesID.channel, broadcasting: Broadcasting<DocumentWrite>.nothing) { dispatch in
            let writes = PassthroughSubject<DocumentWrite, Never>()
            let running = writes
                .eraseToPublisher()
                .flatMap { write in environment.perform(write).materialize().map { (write.document, $0) } }
                .scan(Unsaved()) { $0.after($1.0, $1.1) }
                .filter(\.isChanged)
                .sink { dispatch(.unsavedChanged($0.documents)) }
            return ChannelHandler(receive: { writes.send($0) }, cancel: { running.cancel() })
        }
    }
}

/// The documents whose last write failed, and whether the last write is what made them these.
private struct Unsaved: Sendable {
    var documents: Set<UUID> = []
    var isChanged = false

    func after(_ document: UUID, _ result: Result<Void, PersistenceError>) -> Self {
        let now = result.success == nil ? documents.union([document]) : documents.subtracting([document])
        return Self(documents: now, isChanged: now != documents)
    }
}

private extension HomeModule.Environment {
    func perform(_ write: DocumentWrite) -> Publisher<Void, PersistenceError> {
        switch write {
        case let .save(document): saveDocument(document)
        case let .delete(id): deleteDocument(id)
        }
    }
}
