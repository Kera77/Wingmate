import Foundation

/// The calculator's lines together (spec SZ-12…SZ-15, SZ-19…SZ-31): variables ("price = 1200"),
/// "20% of 340", units ("5 km in mi"), a total of the lines above ("total"), automatic block
/// sums, chained operations ("+20"), "ans", named blocks and comments ("// …").
enum CalculatorSheet {
    /// Settings › Modules › Calculator › Auto-sum blocks (spec SZ-25).
    static let autoSumKey = "calculatorAutoSum"

    static var autoSumsBlocks: Bool {
        UserDefaults.standard.object(forKey: autoSumKey) as? Bool ?? true
    }

    /// One evaluated line.
    struct Line: Equatable {
        var result: String?
        /// The value of a line with a result; nil for text, comments and empty lines.
        var value: Double?
        /// The unit the value is in ("km"), if it has one (spec SZ-23).
        var unit: String?
        /// Counts in the block's Σ: a result that is no variable definition (spec SZ-21).
        var counts = false
        /// The rate a currency result used, for its tooltip (spec SZ-40); stale: offline (spec SZ-41).
        var note: String?
        var isStale = false
    }

    /// A block with an automatic sum or chain result, shown on the empty line after it (spec SZ-20).
    struct Block: Equatable {
        /// The block's lines.
        var lines: Range<Int>
        /// The empty line the Σ is shown on.
        var footerLine: Int
        /// The values that went into it, converted into `unit`.
        var values: [Double]
        var unit: String?
        /// A chained block shows its end result ("= 345") instead of a sum (spec SZ-22).
        var isChain: Bool
        var value: Double

        var shown: String { (isChain ? "= " : "") + CalculatorSheet.withUnit(value, unit) }
        /// What "Copy All" writes after the block (spec SZ-24).
        var summaryLine: String { (isChain ? "= " : "Σ = ") + CalculatorSheet.plain(CalculatorSheet.withUnit(value, unit)) }
        var average: Double { values.isEmpty ? 0 : values.reduce(0, +) / Double(values.count) }
        var averageShown: String { "⌀ " + CalculatorSheet.withUnit(average, unit) }

        /// Average, minimum, maximum and count, for the tooltip (spec SZ-28).
        var statistics: String {
            guard let low = values.min(), let high = values.max() else { return "" }
            return "Average \(CalculatorSheet.withUnit(average, unit)) · Min \(CalculatorSheet.withUnit(low, unit)) · "
                + "Max \(CalculatorSheet.withUnit(high, unit)) · \(values.count) items"
        }
    }

    struct Sheet: Equatable {
        var lines: [Line]
        var blocks: [Block]

        func block(onFooter line: Int) -> Block? { blocks.first { $0.footerLine == line } }
        func block(containing line: Int) -> Block? { blocks.first { $0.lines.contains(line) || $0.footerLine == line } }

        /// The sum of every block's Σ, when there are at least two (spec SZ-30).
        var grandTotal: String? {
            guard blocks.count > 1,
                  let total = CalculatorSheet.sum(blocks.map { ($0.value, $0.unit) }) else { return nil }
            return "Σ all " + CalculatorSheet.withUnit(total.value, total.unit)
        }

        /// Sum, average and count of the results on the given lines (spec SZ-27).
        func selectionSummary(_ range: ClosedRange<Int>) -> String? {
            let picked = range.compactMap { lines.indices.contains($0) ? lines[$0] : nil }
                .compactMap { line in line.value.map { ($0, line.unit) } }
            guard picked.count > 1, let total = CalculatorSheet.sum(picked) else { return nil }
            let average = total.value / Double(picked.count)
            return "Σ \(CalculatorSheet.withUnit(total.value, total.unit)) · ⌀ \(CalculatorSheet.withUnit(average, total.unit))"
                + " · \(picked.count) items"
        }
    }

    /// One result per line, nil where the line is no calculation.
    static func results(for lines: [String], autoSum: Bool = true) -> [String?] {
        analyze(lines, autoSum: autoSum).lines.map(\.result)
    }

    // swiftlint:disable:next function_body_length cyclomatic_complexity
    static func analyze(_ lines: [String], autoSum: Bool = true) -> Sheet {
        var variables: [String: Double] = [:]
        // The currency a variable holds (spec SZ-38).
        var currencies: [String: String] = [:]
        var output: [Line] = []
        var blocks: [Block] = []
        // The current block (spec SZ-19).
        var blockStart = 0
        var totalValues: [Double] = []
        var hasTotal = false
        var isChain = false
        var name: String?
        var running: Double?
        var previous: Double?

        func close(at index: Int) {
            defer {
                totalValues = []
                hasTotal = false
                isChain = false
                name = nil
                running = nil
                blockStart = index + 1
            }
            guard autoSum, !hasTotal, blockStart < index else { return }
            let counted = output[blockStart..<index].filter(\.counts)
            guard counted.count > 1 else { return }
            let value: Double
            var unit: String?
            let values: [Double]
            if isChain {
                guard let last = running else { return }
                value = last
                values = counted.compactMap(\.value)
            } else {
                guard let total = sum(counted.compactMap { line in line.value.map { ($0, line.unit) } }) else { return }
                value = total.value
                unit = total.unit
                values = counted.compactMap { line in line.value.flatMap { convert($0, from: line.unit, to: unit) } }
            }
            blocks.append(Block(lines: blockStart..<index, footerLine: index, values: values, unit: unit, isChain: isChain, value: value))
            if let name { variables[name] = value }
        }

        for (index, raw) in lines.enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty {
                close(at: index)
                output.append(Line())
                continue
            }
            // A comment (spec SZ-31).
            if line.hasPrefix("//") {
                output.append(Line())
                continue
            }
            var known = variables
            if let previous {
                known["ans"] = previous
                known["_"] = previous
            }
            if totalWords.contains(line.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ":="))) {
                hasTotal = true
                defer { totalValues = [] }
                guard !totalValues.isEmpty else {
                    output.append(Line())
                    continue
                }
                let total = totalValues.reduce(0, +)
                output.append(Line(result: CalculatorEngine.format(total), value: total))
                previous = total
                continue
            }
            // Currencies at the day's rate (spec SZ-36…SZ-38).
            let money = percentOf(substitute(substituteMoney(line, known, currencies), known))
            let prepare: (String) -> String = { percentOf(substitute(substituteMoney($0, known, currencies), known)) }
            if let assignment = moneyAssignment(in: line, prepare: prepare) {
                variables[assignment.name] = assignment.value
                currencies[assignment.name] = assignment.code
                previous = assignment.value
                output.append(Line(
                    result: CurrencyMath.format(assignment.value) + " " + assignment.code, value: assignment.value, unit: assignment.code
                ))
                continue
            }
            if let assignment = assignment(in: line, variables: known) {
                variables[assignment.name] = assignment.value
                totalValues.append(assignment.value)
                previous = assignment.value
                running = assignment.value
                output.append(Line(result: CalculatorEngine.format(assignment.value), value: assignment.value))
                continue
            }
            // "+20" works on the block's previous result (spec SZ-22).
            if let base = running, let first = line.first, chainOperators.contains(first),
               let value = CalculatorEngine.evaluate(percentOf(literal(base) + substitute(line, known))) {
                isChain = true
                running = value
                previous = value
                totalValues.append(value)
                output.append(Line(result: CalculatorEngine.format(value), value: value, counts: true))
                continue
            }
            let substituted = substitute(line, known)
            if let converted = UnitConversion.convertValue(substituted) {
                running = converted.value
                previous = converted.value
                totalValues.append(converted.value)
                output.append(Line(
                    result: CalculatorEngine.format(converted.value) + " " + converted.unit,
                    value: converted.value, unit: converted.unit, counts: true
                ))
                continue
            }
            if let currencyLine = currencyLine(money) {
                if let value = currencyLine.value {
                    running = value
                    previous = value
                    totalValues.append(value)
                }
                output.append(currencyLine)
                continue
            }
            let expression = percentOf(substituted)
            guard let shown = CalculatorEngine.result(for: expression), let value = CalculatorEngine.evaluate(expression) else {
                // A text line opening the block names it (spec SZ-29).
                if index == blockStart, let title = blockName(line) { name = title }
                output.append(Line())
                continue
            }
            running = value
            previous = value
            totalValues.append(value)
            output.append(Line(result: shown, value: value, unit: UnitConversion.trailingUnit(in: line), counts: true))
        }
        return Sheet(lines: output, blocks: blocks)
    }

    static let totalWords: Set<String> = ["total", "sum", "összesen", "osszesen", "össz"]
    private static let chainOperators: Set<Character> = ["+", "-", "*", "/", "^", "×", "÷", "·", "−", "–"]

    /// "Bevásárlás:" → "bevásárlás": starts with a letter, no digits (spec SZ-29).
    static func blockName(_ line: String) -> String? {
        let name = line.trimmingCharacters(in: CharacterSet(charactersIn: ": ")).lowercased()
        guard let first = name.first, first.isLetter, name.count <= 40, !name.contains(where: \.isNumber),
              !totalWords.contains(name) else { return nil }
        return name
    }

    /// Values in units added up in the first one's unit; nil when units are mixed (spec SZ-23).
    static func sum(_ values: [(value: Double, unit: String?)]) -> (value: Double, unit: String?)? {
        guard let first = values.first else { return nil }
        var total = 0.0
        for item in values {
            guard let converted = convert(item.value, from: item.unit, to: first.unit) else { return nil }
            total += converted
        }
        return (total, first.unit)
    }

    static func convert(_ value: Double, from unit: String?, to target: String?) -> Double? {
        // Currencies at the day's rate (spec SZ-42).
        if let unit, let target, let converted = CurrencyMath.convert(value, from: unit, to: target) { return converted }
        switch (unit, target) {
        case (nil, nil): return value
        case let (source?, destination?): return UnitConversion.convert(value, from: source, to: destination)
        default: return nil
        }
    }

    static func withUnit(_ value: Double, _ unit: String?) -> String {
        if let unit, CurrencyMath.knownCodes.contains(unit) { return CurrencyMath.format(value) + " " + unit }
        return CalculatorEngine.format(value) + (unit.map { " " + $0 } ?? "")
    }

    /// Without the non-breaking thousands spaces, for the clipboard.
    static func plain(_ shown: String) -> String {
        shown.replacingOccurrences(of: "\u{00A0}", with: "")
    }

    /// Non-breaking spaces as plain ones, as "Copy All" always wrote them.
    static func plainSpaces(_ shown: String) -> String {
        shown.replacingOccurrences(of: "\u{00A0}", with: " ")
    }

    /// A value the tokenizer reads back: no exponent.
    static func literal(_ value: Double) -> String {
        "(" + String(format: "%.12f", value) + ")"
    }

    /// "name = expression", the name starting with a letter.
    static func assignment(in line: String, variables: [String: Double]) -> (name: String, value: Double)? {
        guard let match = line.range(of: #"^\p{L}[\p{L}\p{N}_]*\s*="#, options: .regularExpression) else { return nil }
        let name = line[match].dropLast().trimmingCharacters(in: .whitespaces).lowercased()
        let expression = String(line[match.upperBound...])
        guard let value = CalculatorEngine.evaluate(percentOf(substitute(expression, variables))) else { return nil }
        return (name, value)
    }

    /// Known names replaced by their values, as whole words.
    static func substitute(_ line: String, _ variables: [String: Double]) -> String {
        var result = line
        for (name, value) in variables.sorted(by: { $0.key.count > $1.key.count }) {
            let pattern = "(?<![\\p{L}\\p{N}_])" + NSRegularExpression.escapedPattern(for: name) + "(?![\\p{L}\\p{N}_])"
            result = result.replacingOccurrences(
                of: pattern, with: literal(value), options: [.regularExpression, .caseInsensitive]
            )
        }
        return result
    }

    /// "20% of 340" → "(20/100)*(340)".
    static func percentOf(_ line: String) -> String {
        line.replacingOccurrences(
            of: #"(\d+(?:[.,]\d+)?)\s*%\s*of\s*"#, with: "($1/100)*", options: [.regularExpression, .caseInsensitive]
        )
    }
}

/// "5 km in mi", "70 kg to lb", "30 c in f" (spec SZ-14).
enum UnitConversion {
    private static let units: [String: Dimension] = [
        "mm": UnitLength.millimeters, "cm": UnitLength.centimeters, "m": UnitLength.meters, "km": UnitLength.kilometers,
        "in": UnitLength.inches, "inch": UnitLength.inches, "ft": UnitLength.feet, "yd": UnitLength.yards,
        "mi": UnitLength.miles, "mile": UnitLength.miles, "miles": UnitLength.miles,
        "g": UnitMass.grams, "kg": UnitMass.kilograms, "lb": UnitMass.pounds, "lbs": UnitMass.pounds, "oz": UnitMass.ounces,
        "c": UnitTemperature.celsius, "°c": UnitTemperature.celsius, "f": UnitTemperature.fahrenheit,
        "°f": UnitTemperature.fahrenheit, "k": UnitTemperature.kelvin,
        "ml": UnitVolume.milliliters, "l": UnitVolume.liters, "gal": UnitVolume.gallons,
        "kmh": UnitSpeed.kilometersPerHour, "km/h": UnitSpeed.kilometersPerHour, "mph": UnitSpeed.milesPerHour,
        "b": UnitInformationStorage.bytes, "kb": UnitInformationStorage.kilobytes, "mb": UnitInformationStorage.megabytes,
        "gb": UnitInformationStorage.gigabytes, "tb": UnitInformationStorage.terabytes,
        "s": UnitDuration.seconds, "sec": UnitDuration.seconds, "min": UnitDuration.minutes, "h": UnitDuration.hours
    ]

    static func convert(_ line: String) -> String? {
        convertValue(line).map { CalculatorEngine.format($0.value) + " " + $0.unit }
    }

    /// The converted value and its target unit's name.
    static func convertValue(_ line: String) -> (value: Double, unit: String)? {
        let pattern = #"^(.+?)\s*([a-zA-Z°/]+)\s+(?:in|to|->)\s+([a-zA-Z°/]+)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
              let valueRange = Range(match.range(at: 1), in: line),
              let fromRange = Range(match.range(at: 2), in: line),
              let toRange = Range(match.range(at: 3), in: line),
              let value = CalculatorEngine.evaluate(String(line[valueRange])),
              let converted = convert(value, from: line[fromRange].lowercased(), to: line[toRange].lowercased())
        else { return nil }
        return (converted, line[toRange].lowercased())
    }

    /// A value from one unit to another of the same kind ("km" → "m").
    static func convert(_ value: Double, from: String, to target: String) -> Double? {
        guard let source = units[from], let destination = units[target], type(of: source) == type(of: destination) else { return nil }
        if source == destination { return value }
        return Measurement(value: value, unit: source).converted(to: destination).value
    }

    /// The known unit after a calculation's last number: "2 * 2,5 km" → "km" (spec SZ-23).
    static func trailingUnit(in line: String) -> String? {
        guard let match = line.range(of: #"[\d)%]\s*([a-zA-Z°/]+)\s*$"#, options: .regularExpression) else { return nil }
        let word = line[match].drop { !$0.isLetter && $0 != "°" }.trimmingCharacters(in: .whitespaces).lowercased()
        return units[word] == nil ? nil : word
    }
}
