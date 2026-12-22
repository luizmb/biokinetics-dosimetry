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
    /// document deleted right after it. A write that fails is dropped and the next one runs.
    static func documentWrites(_ environment: HomeModule.Environment) -> Self {
        Channel(id: DocumentWritesID.channel, broadcasting: Broadcasting<DocumentWrite>.nothing) { _ in
            let writes = PassthroughSubject<DocumentWrite, Never>()
            let running = writes
                .eraseToPublisher()
                .flatMap { environment.perform($0).materialize() }
                .sink { _ in }
            return ChannelHandler(receive: { writes.send($0) }, cancel: { running.cancel() })
        }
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
