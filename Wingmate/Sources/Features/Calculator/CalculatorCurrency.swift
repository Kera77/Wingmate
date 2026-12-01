import Foundation
import Observation
import os
import SwiftUI

/// The day's official exchange rates, as forints for one unit of each currency (spec SZ-36…SZ-44).
struct CurrencyRates: Codable, Equatable, Sendable {
    /// The day the bank published them for.
    var day: Date
    /// "MNB" or "ECB".
    var source: String
    /// Forints for one unit: "EUR" → 368,44; "HUF" is 1.
    var forints: [String: Double]
    var fetched: Date

    /// Units of `target` for one `code` (spec SZ-40).
    func rate(_ code: String, in target: String) -> Double? {
        guard let from = forints[code], let toward = forints[target], toward > 0 else { return nil }
        return from / toward
    }

    /// The rates are older than the bank's last publication and could not be fetched again
    /// within the hour: offline (spec SZ-41). On a bank holiday a fresh fetch is not stale.
    func isStale(now: Date = Date()) -> Bool {
        day < CurrencyRateService.lastPublication(before: now) && now.timeIntervalSince(fetched) > 3600
    }

    /// A newer publication may be out (spec SZ-39).
    func isDue(now: Date = Date()) -> Bool {
        day < CurrencyRateService.lastPublication(before: now)
    }
}

/// A currency named in a line, and whether it stands before its number.
struct CurrencyMention {
    let range: NSRange
    let code: String
    let isPrefix: Bool
}

/// A variable given an amount of money (spec SZ-38).
struct MoneyAssignment {
    let name: String
    let value: Double
    let code: String
}

/// Reads a currency in a calculator line and turns it into forints (spec SZ-36…SZ-38, SZ-42).
enum CurrencyMath {
    /// Words and signs for a currency besides its code (spec SZ-37).
    private static let names: [String: String] = [
        "€": "EUR", "euro": "EUR", "euró": "EUR", "euros": "EUR", "eur": "EUR",
        "$": "USD", "dollar": "USD", "dollars": "USD", "dollár": "USD",
        "£": "GBP", "ft": "HUF", "forint": "HUF", "huf": "HUF",
        "zł": "PLN", "kč": "CZK", "¥": "JPY"
    ]
    /// Currencies known before any rate came: the MNB's list (spec SZ-37).
    static let knownCodes: Set<String> = [
        "AUD", "BRL", "CAD", "CHF", "CNY", "CZK", "DKK", "EUR", "GBP", "HKD", "IDR", "ILS", "INR", "ISK", "JPY",
        "KRW", "MXN", "MYR", "NOK", "NZD", "PHP", "PLN", "RON", "RSD", "SEK", "SGD", "THB", "TRY", "UAH", "USD", "ZAR", "HUF"
    ]

    /// The rates the calculator uses now; kept by the service, read anywhere.
    private static let store = OSAllocatedUnfairLock<CurrencyRates?>(initialState: nil)
    static var current: CurrencyRates? { store.withLock { $0 } }
    static func use(_ rates: CurrencyRates?) { store.withLock { $0 = rates } }

    /// The code of a word, if it names a currency.
    static func code(of word: String) -> String? {
        let lower = word.lowercased()
        if let named = names[lower] { return named }
        let upper = word.uppercased()
        return word.count == 3 && knownCodes.contains(upper) ? upper : nil
    }

    /// What a currency line gives (spec SZ-36, SZ-40, SZ-41).
    struct Outcome: Equatable {
        var value: Double?
        var code: String
        /// The first currency in the line.
        var source: String
        /// "1 EUR = 386,42 HUF · MNB, 1 Dec"
        var note: String
        var isStale: Bool
    }

    private static let alias: String = {
        let words = (Array(names.keys) + knownCodes.map { $0.lowercased() }).sorted { $0.count > $1.count }
        return words.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
    }()

    /// The line in forints, or nil when it names no currency. A target after `to`, `in`, `->` or `→`;
    /// without one forints, or euros for forints (spec SZ-36, SZ-38).
    static func evaluate(_ line: String, rates: CurrencyRates? = current, now: Date = Date()) -> Outcome? {
        var body = line
        var target: String?
        let targetPattern = #"^(.*?)\s*(?:\bto\b|\bin\b|->|→)\s*(\S+)\s*$"#
        if let regex = try? NSRegularExpression(pattern: targetPattern, options: .caseInsensitive),
           let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
           let head = Range(match.range(at: 1), in: line), let tail = Range(match.range(at: 2), in: line),
           let code = code(of: String(line[tail])) {
            target = code
            body = String(line[head])
        }
        guard let (expression, source) = forints(in: body, rates: rates) else { return nil }
        let goal = target ?? (source == "HUF" ? "EUR" : "HUF")
        guard let rates else { return Outcome(value: nil, code: goal, source: source, note: "No rate yet", isStale: false) }
        guard let total = CalculatorEngine.evaluate(expression), let perUnit = rates.forints[goal], perUnit > 0 else { return nil }
        let shownRate = rates.rate(source == goal ? "EUR" : source, in: source == goal ? "HUF" : goal) ?? 0
        let pair = source == goal ? "1 EUR = \(format(shownRate)) HUF" : "1 \(source) = \(format(shownRate)) \(goal)"
        let stale = rates.isStale(now: now)
        let day = rates.day.formatted(.dateTime.month(.abbreviated).day())
        return Outcome(
            value: total / perUnit, code: goal, source: source,
            note: pair + " · \(rates.source), \(day)" + (stale ? " (offline)" : ""), isStale: stale
        )
    }

    /// Each currency amount times its forints: "10 eur + 5 usd" → "10*(368.44) + 5*(353.1)". The
    /// first currency comes back too; nil when there is none.
    static func forints(in body: String, rates: CurrencyRates?) -> (String, String)? {
        let text = body as NSString
        // After a number or a bracket: "10 eur", "(100+20) usd", "10€"; before one: "€10", "EUR 10".
        let after = #"(?<=[\d)])\s*("# + alias + #")(?![\p{L}])"#
        let before = #"(?<![\p{L}\d])("# + alias + #")\s*(?=[\d(])"#
        var found: [CurrencyMention] = []
        for (pattern, isPrefix) in [(after, false), (before, true)] {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { continue }
            for match in regex.matches(in: body, range: NSRange(location: 0, length: text.length)) {
                guard let code = code(of: text.substring(with: match.range(at: 1))),
                      !found.contains(where: { NSIntersectionRange($0.range, match.range).length > 0 }) else { continue }
                found.append(CurrencyMention(range: match.range, code: code, isPrefix: isPrefix))
            }
        }
        found.sort { $0.range.location < $1.range.location }
        guard let first = found.first?.code else { return nil }
        var rebuilt = ""
        var last = 0
        for item in found {
            let factor = "(" + String(format: "%.10f", rates?.forints[item.code] ?? 1) + ")"
            rebuilt += text.substring(with: NSRange(location: last, length: item.range.location - last))
            rebuilt += item.isPrefix ? factor + "*" : "*" + factor
            last = NSMaxRange(item.range)
        }
        rebuilt += text.substring(from: last)
        return (rebuilt, first)
    }

    /// Two decimals, four under one (spec SZ-40).
    static func round(_ value: Double) -> Double {
        let places = abs(value) < 1 ? 10_000.0 : 100.0
        return (value * places).rounded() / places
    }

    static func format(_ value: Double) -> String {
        CalculatorEngine.format(round(value))
    }

    /// A value from one currency to another, for the block sums (spec SZ-42).
    static func convert(_ value: Double, from: String, to target: String, rates: CurrencyRates? = current) -> Double? {
        guard knownCodes.contains(from), knownCodes.contains(target) else { return nil }
        if from == target { return value }
        return rates?.rate(from, in: target).map { value * $0 }
    }
}

/// Fetches the day's rates: the MNB's official ones, the ECB's when the MNB does not answer
/// (spec SZ-39). Kept on disk, so offline the last ones count.
@MainActor
@Observable
final class CurrencyRateService {
    static let shared = CurrencyRateService()

    private(set) var rates: CurrencyRates?
    private(set) var isUpdating = false
    private(set) var failed = false
    @ObservationIgnored private var lastTry: Date?
    private let defaults: UserDefaults
    private static let key = "calculatorCurrencyRates"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        rates = defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(CurrencyRates.self, from: $0) }
        CurrencyMath.use(rates)
    }

    /// At launch and when the calculator opens: only when a newer publication is due, and at most
    /// hourly after a failure (spec SZ-39).
    func refreshIfStale(now: Date = Date()) {
        guard rates?.isDue(now: now) ?? true else { return }
        // At most hourly: after a failure, and on bank holidays when the newest is older (spec SZ-39).
        if let lastTry, now.timeIntervalSince(lastTry) < 3600 { return }
        refresh()
    }

    func refresh() {
        guard !isUpdating else { return }
        isUpdating = true
        lastTry = Date()
        Task {
            var fetched = await Self.fetchMNB()
            if fetched == nil { fetched = await Self.fetchECB() }
            isUpdating = false
            failed = fetched == nil
            DiagnosticsLog.append("calculator", fetched.map { "rates \($0.source) \($0.forints.count) currencies" } ?? "rates failed")
            guard let fetched else { return }
            rates = fetched
            CurrencyMath.use(fetched)
            if let data = try? JSONEncoder().encode(fetched) { defaults.set(data, forKey: Self.key) }
        }
    }

    /// The MNB publishes on working days around noon, Budapest time; before that the last working day's count.
    nonisolated static func lastPublication(before now: Date) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
        var day = calendar.startOfDay(for: now)
        if calendar.component(.hour, from: now) < 12 { day = calendar.date(byAdding: .day, value: -1, to: day) ?? day }
        while calendar.isDateInWeekend(day) { day = calendar.date(byAdding: .day, value: -1, to: day) ?? day }
        return day
    }

    // MARK: - Sources

    nonisolated private static func fetchMNB() async -> CurrencyRates? {
        guard let url = URL(string: "http://www.mnb.hu/arfolyamok.asmx") else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("text/xml; charset=utf-8", forHTTPHeaderField: "Content-Type")
        let action = "http://www.mnb.hu/webservices/MNBArfolyamServiceSoap/GetCurrentExchangeRates"
        request.setValue("\"\(action)\"", forHTTPHeaderField: "SOAPAction")
        let envelope = "<?xml version=\"1.0\" encoding=\"utf-8\"?>"
            + "<soap:Envelope xmlns:soap=\"http://schemas.xmlsoap.org/soap/envelope/\"><soap:Body>"
            + "<GetCurrentExchangeRates xmlns=\"http://www.mnb.hu/webservices/\"/></soap:Body></soap:Envelope>"
        request.httpBody = Data(envelope.utf8)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return String(bytes: data, encoding: .utf8).flatMap { parseMNB($0) }
    }

    /// `<Day date="2026-12-01"><Rate unit="100" curr="JPY">211,22</Rate>…`, escaped inside the SOAP answer.
    nonisolated static func parseMNB(_ text: String, now: Date = Date()) -> CurrencyRates? {
        let xml = text.replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
        guard let dayText = xml.firstMatch(of: /<Day date="(\d{4}-\d{2}-\d{2})"/)?.1, let day = isoDay(String(dayText)) else { return nil }
        var forints: [String: Double] = ["HUF": 1]
        for match in xml.matches(of: /<Rate unit="(\d+)" curr="([A-Z]{3})">([\d,\.]+)<\/Rate>/) {
            guard let unit = Double(match.1), unit > 0,
                  let value = Double(match.3.replacingOccurrences(of: ",", with: ".")) else { continue }
            forints[String(match.2)] = value / unit
        }
        return forints["EUR"] == nil ? nil : CurrencyRates(day: day, source: "MNB", forints: forints, fetched: now)
    }

    nonisolated private static func fetchECB() async -> CurrencyRates? {
        guard let url = URL(string: "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml"),
              let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return String(bytes: data, encoding: .utf8).flatMap { parseECB($0) }
    }

    /// `<Cube time='2026-12-01'>` and `<Cube currency='HUF' rate='386.42'/>`, in euros.
    nonisolated static func parseECB(_ xml: String, now: Date = Date()) -> CurrencyRates? {
        guard let dayText = xml.firstMatch(of: /time=['"](\d{4}-\d{2}-\d{2})['"]/)?.1, let day = isoDay(String(dayText)) else { return nil }
        var euros: [String: Double] = ["EUR": 1]
        for match in xml.matches(of: /currency=['"]([A-Z]{3})['"]\s+rate=['"]([\d\.]+)['"]/) {
            if let value = Double(match.2), value > 0 { euros[String(match.1)] = value }
        }
        guard let huf = euros["HUF"] else { return nil }
        let forints = euros.mapValues { huf / $0 }
        return CurrencyRates(day: day, source: "ECB", forints: forints, fetched: now)
    }

    nonisolated private static func isoDay(_ text: String) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Budapest") ?? .current
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

// MARK: - Currency lines in the sheet (spec SZ-36…SZ-42)

extension CalculatorSheet {
    /// A variable holding money comes back with its currency: "ár" → "(120.0) eur" (spec SZ-38).
    static func substituteMoney(_ line: String, _ variables: [String: Double], _ currencies: [String: String]) -> String {
        guard !currencies.isEmpty else { return line }
        var result = line
        for (name, code) in currencies.sorted(by: { $0.key.count > $1.key.count }) {
            guard let value = variables[name] else { continue }
            let pattern = "(?<![\\p{L}\\p{N}_])" + NSRegularExpression.escapedPattern(for: name) + "(?![\\p{L}\\p{N}_])"
            result = result.replacingOccurrences(
                of: pattern, with: literal(value) + " " + code.lowercased(), options: [.regularExpression, .caseInsensitive]
            )
        }
        return result
    }

    /// "ár = 120 eur": the amount stays in its own currency (spec SZ-38).
    static func moneyAssignment(in line: String, prepare: (String) -> String = { $0 }) -> MoneyAssignment? {
        guard let match = line.range(of: #"^\p{L}[\p{L}\p{N}_]*\s*="#, options: .regularExpression) else { return nil }
        let name = line[match].dropLast().trimmingCharacters(in: .whitespaces).lowercased()
        let expression = prepare(String(line[match.upperBound...]))
        guard let outcome = CurrencyMath.evaluate(expression + " to " + (firstCode(in: expression) ?? "HUF")),
              let value = outcome.value else { return nil }
        return MoneyAssignment(name: name, value: CurrencyMath.round(value), code: outcome.code)
    }

    private static func firstCode(in expression: String) -> String? {
        CurrencyMath.forints(in: expression, rates: nil)?.1
    }

    /// A line with money: its result in the target currency, the rate as the tooltip (spec SZ-36, SZ-40, SZ-41).
    static func currencyLine(_ line: String) -> Line? {
        guard let outcome = CurrencyMath.evaluate(line) else { return nil }
        guard let value = outcome.value else {
            return Line(result: "No rate yet", note: "The day's exchange rates could not be fetched yet")
        }
        let rounded = CurrencyMath.round(value)
        return Line(
            result: CurrencyMath.format(rounded) + " " + outcome.code, value: rounded, unit: outcome.code,
            counts: true, note: outcome.note, isStale: outcome.isStale
        )
    }
}

/// Settings › Modules › Calculator: where the rates come from, when, and Update now (spec SZ-43).
struct CurrencyRatesRow: View {
    var service: CurrencyRateService

    var body: some View {
        HStack(spacing: 8) {
            Text(text).foregroundStyle(.secondary)
            Spacer()
            Button(service.isUpdating ? "Updating…" : "Update now") { service.refresh() }
                .disabled(service.isUpdating)
        }
    }

    private var text: String {
        guard let rates = service.rates else {
            return service.failed ? "Currency rates: could not be fetched" : "Currency rates: not fetched yet"
        }
        return "Currency rates: \(rates.source) · \(rates.day.formatted(.dateTime.month(.abbreviated).day()))"
            + ", fetched \(rates.fetched.formatted(date: .omitted, time: .shortened))"
    }
}
