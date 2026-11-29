import Foundation

/// A compiled real relation; boundaries are residuals whose zero contours form its edges.
struct GraphRelation: Sendable {
    enum Comparison: String, Sendable { case equal = "=", notEqual = "!=", less = "<", lessEqual = "<=", greater = ">", greaterEqual = ">=" }
    struct Clause: Sendable {
        let lhs: GraphExpression
        let rhs: GraphExpression
        let comparison: Comparison
    }
    let source: String
    let clauses: [Clause]
    let boundaries: [GraphExpression]
    let explicitY: GraphExpression?
    let explicitX: GraphExpression?
    let variables: Set<String>
    var isInequality: Bool { clauses.contains { $0.comparison != .equal } }

    init(_ source: String) throws {
        guard source.unicodeScalars.count <= 512 else { throw GraphExpression.ExpressionError.invalid("Equation is too long") }
        let text = Self.unwrap(source.trimmingCharacters(in: .whitespacesAndNewlines))
            .replacingOccurrences(of: "≤", with: "<=").replacingOccurrences(of: "≥", with: ">=")
            .replacingOccurrences(of: "≠", with: "!=").replacingOccurrences(of: "==", with: "=")
        guard !text.isEmpty else { throw GraphExpression.ExpressionError.invalid("Enter an expression or equation") }
        self.source = source
        let (terms, operators) = try Self.split(text)
        var compiled: [Clause] = []
        if operators.isEmpty {
            let value = try GraphExpression(text)
            compiled = [Clause(lhs: try GraphExpression("y"), rhs: value, comparison: .equal)]
        } else {
            let expressions = try terms.map { try GraphExpression($0) }
            compiled = operators.indices.map { Clause(lhs: expressions[$0], rhs: expressions[$0+1], comparison: operators[$0]) }
        }
        clauses = compiled
        boundaries = compiled.map { GraphExpression.difference($0.lhs, $0.rhs) }
        variables = compiled.reduce(into: Set<String>()) { result, clause in
            result.formUnion(clause.lhs.variables); result.formUnion(clause.rhs.variables)
        }.subtracting(["x","y"])
        var y: GraphExpression?, x: GraphExpression?
        if compiled.count == 1, let clause = compiled.first, clause.comparison == .equal {
            let lhs = Self.unwrap(clause.lhs.source.trimmingCharacters(in: .whitespacesAndNewlines)).lowercased()
            let rhs = Self.unwrap(clause.rhs.source.trimmingCharacters(in: .whitespacesAndNewlines)).lowercased()
            if lhs == "y", !clause.rhs.variables.contains("y") { y = clause.rhs }
            else if rhs == "y", !clause.lhs.variables.contains("y") { y = clause.lhs }
            if lhs == "x", !clause.rhs.variables.contains("x") { x = clause.rhs }
            else if rhs == "x", !clause.lhs.variables.contains("x") { x = clause.lhs }
        }
        explicitY = y; explicitX = x
    }

    /// Nil denotes a point outside the real domain or an unbound parameter.
    func contains(x: Double, y: Double, variables: [String: Double] = [:], angleUnit: GraphExpression.AngleUnit = .radians) -> Bool? {
        var included = true
        for clause in clauses {
            guard let lhs = clause.lhs.evaluate(x: x,y: y,variables: variables,angleUnit: angleUnit),
                  let rhs = clause.rhs.evaluate(x: x,y: y,variables: variables,angleUnit: angleUnit) else { return nil }
            let tolerance = 1e-10 * max(1,abs(lhs),abs(rhs))
            let result: Bool
            switch clause.comparison {
            case .equal: result = abs(lhs-rhs) <= tolerance
            case .notEqual: result = abs(lhs-rhs) > tolerance
            case .less: result = lhs < rhs
            case .lessEqual: result = lhs <= rhs
            case .greater: result = lhs > rhs
            case .greaterEqual: result = lhs >= rhs
            }
            included = included && result
        }
        return included
    }

    private static func unwrap(_ input: String) -> String {
        var text = input
        while text.first == "(", text.last == ")" {
            var depth = 0, wraps = true
            for (index,c) in text.enumerated() {
                if c == "(" { depth += 1 }; if c == ")" { depth -= 1 }
                if depth == 0 && index < text.count-1 { wraps = false; break }
                if depth < 0 { wraps = false; break }
            }
            guard wraps, depth == 0 else { break }
            text = String(text.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return text
    }
    private static func split(_ text: String) throws -> ([String],[Comparison]) {
        let chars = Array(text)
        var depth = 0, start = 0, i = 0
        var terms: [String] = [], operators: [Comparison] = []
        while i < chars.count {
            let c = chars[i]
            if c == "(" { depth += 1 }
            else if c == ")" { depth -= 1 }
            guard depth >= 0, depth <= 64 else { throw GraphExpression.ExpressionError.invalid("Unbalanced or deeply nested equation") }
            if depth == 0 && (c == "=" || c == "<" || c == ">" || (c == "!" && i+1 < chars.count && chars[i+1] == "=")) {
                terms.append(String(chars[start..<i]))
                var token = String(c)
                if i+1 < chars.count && chars[i+1] == "=" { i += 1; token += "=" }
                guard let op = Comparison(rawValue: token) else { throw GraphExpression.ExpressionError.invalid("Invalid comparison") }
                operators.append(op)
                guard operators.count <= 8 else { throw GraphExpression.ExpressionError.invalid("Too many comparisons") }
                start = i+1
            }
            i += 1
        }
        guard depth == 0 else { throw GraphExpression.ExpressionError.invalid("Missing closing parenthesis") }
        terms.append(String(chars[start...]))
        guard terms.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else { throw GraphExpression.ExpressionError.invalid("Each comparison needs two expressions") }
        return (terms,operators)
    }
}
