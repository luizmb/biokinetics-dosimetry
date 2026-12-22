import Domain
import Foundation

/// Parses a transfer-rate matrix CSV into a `CompartmentalModel`.
///
/// **Expected format** (first row = header, first column = row label):
///
/// ```
/// Name,Plasma,Tissue,Urine
/// Plasma,,0.5,0.2
/// Tissue,0.3,,
/// Urine,,,
/// ```
///
/// - `matrix[i][j]` is the transfer rate (day⁻¹) *from* row-i compartment *to* col-j compartment.
/// - Empty cells and zero values produce no connection.
/// - The first header cell is ignored (use any label or leave blank).
/// - Columns with a blank header, and rows whose label isn't in the header, are ignored.
/// - A name that labels two columns, or two rows, is an error: its rates would be ambiguous.
/// - Intake and sink compartments are detected by topology (same heuristic as the IPEN XML importer).
public func parseCSVRateMatrix(data: Data) -> Result<CompartmentalModel, CSVParseError> {
    decodeText(data)
        .flatMap(parseRows)
        .flatMap(rateMatrix)
        .map(compartmentalModel)
}

// MARK: - Steps

/// The compartments' names, and the rates between them by position in `names`.
private struct RateMatrix {
    struct Rate {
        let from: Int
        let to: Int
        let value: Double
    }

    let names: [String]
    let rates: [Rate]
}

private func decodeText(_ data: Data) -> Result<String, CSVParseError> {
    (String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1))
        .map(Result.success) ?? .failure(.invalidEncoding)
}

private func parseRows(_ text: String) -> Result<[[String]], CSVParseError> {
    csvTable.parseAll(text[...])
        .map { rows in
            rows.map { $0.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) } }.filter { $0 != [""] }
        }
        .mapError { error in
            .malformed(
                line: text[..<(error.position ?? text.endIndex)].count(where: \.isNewline) + 1,
                expected: error.expected
            )
        }
}

private func rateMatrix(_ rows: [[String]]) -> Result<RateMatrix, CSVParseError> {
    guard let header = rows.first, rows.count >= 2 else { return .failure(.tooFewRows) }

    // Each compartment keeps the column its name is in, so a blank header doesn't shift the ones after it.
    let columns = header.enumerated().dropFirst().filter { !$0.element.isEmpty }
    let names = columns.map(\.element)
    guard !names.isEmpty else { return .failure(.noCompartments) }

    let labels = rows.dropFirst().compactMap(\.first).filter(names.contains)
    if let duplicate = firstDuplicate(in: names) ?? firstDuplicate(in: labels) {
        return .failure(.duplicateCompartment(name: duplicate))
    }

    let rates = rows.dropFirst().flatMap { row -> [RateMatrix.Rate] in
        guard let from = names.firstIndex(where: { $0 == row.first }) else { return [] }
        return columns.enumerated().compactMap { to, column in
            guard from != to, row.indices.contains(column.offset),
                  let value = Double(row[column.offset]), value > 0 else { return nil }
            return RateMatrix.Rate(from: from, to: to, value: value)
        }
    }
    return .success(RateMatrix(names: names, rates: rates))
}

private func firstDuplicate(in names: [String]) -> String? {
    names.enumerated().first { names.prefix($0.offset).contains($0.element) }?.element
}

private func compartmentalModel(_ matrix: RateMatrix) -> CompartmentalModel {
    let names = matrix.names
    let ids = names.indices.map { "c\($0)" }
    let connections = matrix.rates.map { CompartmentConnection(from: ids[$0.from], to: ids[$0.to], rate: $0.value) }

    let destIds = Set(connections.map(\.to))
    let sourceIds = Set(connections.map(\.from))

    let noInbound = ids.filter { !destIds.contains($0) }
    let intakeIds: Set<String> = noInbound.isEmpty
        ? {
            let outDegree = Dictionary(grouping: connections, by: \.from).mapValues(\.count)
            let maxDeg = outDegree.values.max() ?? 0
            return Set(ids.filter { (outDegree[$0] ?? 0) == maxDeg }.prefix(1))
        }()
        : Set(noInbound)

    let sinkIds = Set(ids.filter { !sourceIds.contains($0) && !intakeIds.contains($0) })
    let equalFraction = intakeIds.isEmpty ? 0.0 : 1.0 / Double(intakeIds.count)

    let nuclide = Nuclide(id: "n0", name: "Imported", halfLife: 0)
    let compartments = zip(names, ids).map { name, id in
        Compartment(
            id: id, nuclideId: "n0", name: name, follow: true,
            intake: intakeIds.contains(id),
            dispose: sinkIds.contains(id),
            fraction: intakeIds.contains(id) ? equalFraction : 0
        )
    }

    return CompartmentalModel(nuclides: [nuclide], compartments: compartments, connections: connections)
}

// MARK: - Error

public enum CSVParseError: LocalizedError, Equatable {
    case invalidEncoding
    case malformed(line: Int, expected: [String])
    case tooFewRows
    case noCompartments
    case duplicateCompartment(name: String)

    public var errorDescription: String? {
        switch self {
        case .invalidEncoding: "CSV file could not be read as UTF-8 or Latin-1 text."
        case let .malformed(line, expected): "CSV line \(line) could not be read: expected \(expected.joined(separator: " or "))."
        case .tooFewRows: "CSV must have at least a header row and one data row."
        case .noCompartments: "No compartment names found in the CSV header row."
        case let .duplicateCompartment(name): "Compartment \"\(name)\" appears more than once in the CSV."
        }
    }
}
