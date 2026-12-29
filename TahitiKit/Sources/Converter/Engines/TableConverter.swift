import Foundation

/// Converts between spreadsheets saved as text and structured data.
struct TableConverter {
    let job: ConversionJob

    func run() throws -> [URL] {
        let data = try Data(contentsOf: job.source)
        let result = switch job.source.pathExtension.lowercased() {
        case "csv": try write(DelimitedText.rows(in: text(data)))
        case "tsv": try write(DelimitedText.rows(in: text(data), separator: "\t"))
        case "json": try write(JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed), named: text(data))
        default: try write(PropertyListSerialization.propertyList(from: data, format: nil), named: "")
        }
        let destination = job.destination()
        try result.write(to: destination)
        return [destination]
    }

    private func text(_ data: Data) throws -> String {
        guard let text = String(bytes: data, encoding: .utf8) ?? String(bytes: data, encoding: .windowsCP1252) else {
            throw ConversionError.unreadable
        }
        return text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
    }

    /// The first row names the columns.
    private func write(_ rows: [[String]]) throws -> Data {
        guard let header = rows.first else { throw ConversionError.notATable }
        switch job.format {
        case .csv: return DelimitedText.data(rows)
        case .tsv: return DelimitedText.data(rows, separator: "\t")
        case .json: return try JSONTable.data(header: header, rows: rows.dropFirst())
        default:
            let records = rows.dropFirst().map { row in
                Dictionary(zip(header, row), uniquingKeysWith: { first, _ in first })
            }
            return try PropertyListSerialization.data(fromPropertyList: Array(records), format: .xml, options: 0)
        }
    }

    private func write(_ object: Any, named source: String) throws -> Data {
        switch job.format {
        case .json:
            guard JSONSerialization.isValidJSONObject(object) else { throw ConversionError.unreadable }
            return try JSONSerialization.data(
                withJSONObject: object,
                options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            )
        case .plist:
            let clean = Self.withoutNulls(object) ?? [String: Any]()
            guard PropertyListSerialization.propertyList(clean, isValidFor: .xml)
            else { throw ConversionError.unreadable }
            return try PropertyListSerialization.data(fromPropertyList: clean, format: .xml, options: 0)
        default: return try write(JSONTable.rows(from: object, source: source))
        }
    }

    /// Property lists have no null.
    private static func withoutNulls(_ value: Any) -> Any? {
        switch value {
        case is NSNull: nil
        case let list as [Any]: list.compactMap(withoutNulls)
        case let fields as [String: Any]: fields.compactMapValues(withoutNulls)
        default: value
        }
    }
}

enum DelimitedText {
    /// Follows RFC 4180: quoted fields may contain separators, line breaks and doubled quotes.
    static func rows(in text: String, separator: Character = ",") throws -> [[String]] {
        let separator = separator == "," ? likelySeparator(in: text) : separator
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var isQuoted = false
        var index = text.startIndex
        func endField() {
            row.append(field)
            field = ""
        }
        func endRow() {
            endField()
            if row != [""] { rows.append(row) }
            row = []
        }
        while index < text.endIndex {
            let character = text[index]
            index = text.index(after: index)
            if isQuoted {
                if character != "\"" {
                    field.append(character)
                } else if index < text.endIndex, text[index] == "\"" {
                    field.append("\"")
                    index = text.index(after: index)
                } else {
                    isQuoted = false
                }
            } else if character == "\"", field.isEmpty {
                isQuoted = true
            } else if character == separator {
                endField()
            } else if character.isNewline {
                endRow()
            } else {
                field.append(character)
            }
        }
        if !field.isEmpty || !row.isEmpty { endRow() }
        return rows
    }

    static func data(_ rows: [[String]], separator: Character = ",") -> Data {
        let text = rows.map { row in
            row.map { field in
                let needsQuotes = field.contains { $0 == separator || $0 == "\"" || $0.isNewline }
                return needsQuotes ? "\"\(field.replacing("\"", with: "\"\""))\"" : field
            }
            .joined(separator: String(separator))
        }
        return Data((text.joined(separator: "\r\n") + "\r\n").utf8)
    }

    /// Spreadsheets in much of Europe and Latin America separate with semicolons.
    private static func likelySeparator(in text: String) -> Character {
        let header = text.prefix { !$0.isNewline }
        return header.count { $0 == ";" } > header.count { $0 == "," } ? ";" : ","
    }
}

enum JSONTable {
    /// Written by hand because dictionaries would lose the order of the columns.
    static func data(header: [String], rows: some Sequence<[String]>) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        func quoted(_ text: String) throws -> String { try String(bytes: encoder.encode(text), encoding: .utf8) ??
            "\"\""
        }
        let keys = try header.map(quoted)
        let records = try rows.map { row in
            let fields = try zip(keys, row).map { key, value in try "    \(key): \(literal(value) ?? quoted(value))" }
            return "  {\n" + fields.joined(separator: ",\n") + "\n  }"
        }
        return Data(("[\n" + records.joined(separator: ",\n") + "\n]\n").utf8)
    }

    /// Numbers and booleans, except codes such as 007 that only look like numbers.
    private static func literal(_ value: String) -> String? {
        let isNumber = value.wholeMatch(of: /-?(?:0|[1-9]\d{0,14})(?:\.\d{1,12})?/) != nil
        return isNumber || value == "true" || value == "false" ? value : nil
    }

    static func rows(from object: Any, source: String) throws -> [[String]] {
        if let list = object as? [[Any]] { return list.map { $0.map(text) } }
        let records = (object as? [[String: Any]]) ?? (object as? [String: Any]).map { [$0] } ?? []
        guard !records.isEmpty else { throw ConversionError.notATable }
        let columns = order(Set(records.flatMap(\.keys)), in: source)
        return [columns] + records.map { record in columns.map { record[$0].map(text) ?? "" } }
    }

    /// Columns appear in the order the file first mentions them.
    private static func order(_ keys: Set<String>, in source: String) -> [String] {
        let places = keys.map { key in (key, source.range(of: "\"\(key)\"")?.lowerBound ?? source.endIndex) }
        return places.sorted { ($0.1, $0.0) < ($1.1, $1.0) }.map(\.0)
    }

    private static func text(_ value: Any) -> String {
        switch value {
        case is NSNull: return ""
        case let text as String: return text
        case let number as NSNumber:
            return CFGetTypeID(number) == CFBooleanGetTypeID() ? (number.boolValue ? "true" : "false") : number
                .stringValue
        case let date as Date: return date.formatted(.iso8601)
        default:
            let data = try? JSONSerialization.data(
                withJSONObject: value,
                options: [.sortedKeys, .withoutEscapingSlashes]
            )
            return data.flatMap { String(bytes: $0, encoding: .utf8) } ?? ""
        }
    }
}
