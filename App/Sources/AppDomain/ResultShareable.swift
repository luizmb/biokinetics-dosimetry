import FP
import Foundation
import Localization
import Parser
#if canImport(CoreTransferable)
import CoreTransferable
import UniformTypeIdentifiers
#endif

// MARK: - What an export is made from

/// Carries the data needed to produce a CSV and generates it lazily when
/// the system share sheet requests the file. No intermediate state needed.
public struct CSVExportInput: Sendable, Equatable {
    public let documentName: String
    public let lingo: FieldLingo
    /// The units `rows` are in: each row's time is in `units.time`.
    public let units: WorkingUnits
    public let compartmentNames: [String]
    public let rows: [(time: Double, values: [Double])]
    /// Set when the run stopped early ("Partial run: stopped at day 41.3 of 200"); the file name
    /// says so, since a note line would break CSV readers.
    public let note: String?

    public init(documentName: String, lingo: FieldLingo, units: WorkingUnits,
                compartmentNames: [String], rows: [(time: Double, values: [Double])], note: String? = nil) {
        self.documentName     = documentName
        self.lingo            = lingo
        self.units            = units
        self.compartmentNames = compartmentNames
        self.rows             = rows
        self.note             = note
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.documentName == rhs.documentName &&
        lhs.lingo == rhs.lingo &&
        lhs.units == rhs.units &&
        lhs.compartmentNames == rhs.compartmentNames &&
        lhs.rows.elementsEqual(rhs.rows, by: ==) &&
        lhs.note == rhs.note
    }
}

extension CSVExportInput {
    /// A header with the time's unit and the compartments' names, then a row for each time. The numbers are written
    /// with a point whatever the locale, as CSV readers expect.
    public var csv: Result<Data, ParseError<String.Index>> {
        let header = ["Time (\(units.time.symbol))"] + compartmentNames
        let cells = rows.map { row in [String(format: "%.6g", row.time)] + row.values.map { String(format: "%.9e", $0) } }
        return csvTable.print([header] + cells).map { Data($0.utf8) }
    }
}

/// Carries the data needed to produce a PDF and generates it lazily.
public struct PDFExportInput: Sendable, Equatable {
    public let documentName: String
    public let lingo: FieldLingo
    /// The units `rows` are in: each row's time is in `units.time`.
    public let units: WorkingUnits
    public let compartmentNames: [String]
    public let rows: [(time: Double, values: [Double])]
    /// Set when the run stopped early; printed under the title.
    public let note: String?
    /// Writes the page's texts when it is drawn. Left out of `==`: it is the same for the whole run of the app.
    let localized: Localizer

    public init(documentName: String, lingo: FieldLingo, units: WorkingUnits,
                compartmentNames: [String], rows: [(time: Double, values: [Double])], note: String? = nil, localized: @escaping Localizer) {
        self.documentName     = documentName
        self.lingo            = lingo
        self.units            = units
        self.compartmentNames = compartmentNames
        self.rows             = rows
        self.note             = note
        self.localized        = localized
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.documentName == rhs.documentName &&
        lhs.lingo == rhs.lingo &&
        lhs.units == rhs.units &&
        lhs.compartmentNames == rhs.compartmentNames &&
        lhs.rows.elementsEqual(rhs.rows, by: ==) &&
        lhs.note == rhs.note
    }
}

// MARK: - Sharing on Apple platforms

#if canImport(CoreTransferable)
extension CSVExportInput: Transferable {
    public static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { try $0.csv.get() }
        .suggestedFileName { $0.documentName + ($0.note == nil ? "" : " (partial)") + ".csv" }
    }
}

extension PDFExportInput: Transferable {
    public static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .pdf) { input in
            try input.generatePDF()
        }
        .suggestedFileName { $0.documentName + ($0.note == nil ? "" : " (partial)") + ".pdf" }
    }
}
#endif
