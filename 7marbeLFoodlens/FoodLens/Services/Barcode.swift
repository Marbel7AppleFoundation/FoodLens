import Foundation

/// Validates retail GTINs without dropping significant digits.
enum Barcode {
    static func validated(_ raw: String) -> String? {
        let code = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard [8, 12, 13, 14].contains(code.count), code.contains(where: { $0 != "0" }),
              code.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        let digits = code.utf8.map { Int($0 - 48) }
        let sum = digits.dropLast().reversed().enumerated().reduce(0) {
            $0 + $1.element * ($1.offset.isMultiple(of: 2) ? 3 : 1)
        }
        guard (10 - sum % 10) % 10 == digits.last else { return nil }
        return code
    }

    static func matches(_ a: String, _ b: String) -> Bool {
        guard let a = validated(a), let b = validated(b) else { return false }
        return a.drop(while: { $0 == "0" }) == b.drop(while: { $0 == "0" })
    }

    /// UPC-E is compressed UPC-A; expand before treating it as a product identifier.
    static func expandUPCE(_ raw: String) -> String? {
        let d = Array(raw)
        guard d.count == 8, raw.utf8.allSatisfy({ (48...57).contains($0) }),
              d[0] == "0" || d[0] == "1" else { return nil }
        let prefix: String
        switch d[6] {
        case "0", "1", "2": prefix = String(d[1...2]) + String(d[6]) + "0000" + String(d[3...5])
        case "3": prefix = String(d[1...3]) + "00000" + String(d[4...5])
        case "4": prefix = String(d[1...4]) + "00000" + String(d[5])
        default: prefix = String(d[1...5]) + "0000" + String(d[6])
        }
        return validated(String(d[0]) + prefix + String(d[7]))
    }
}
