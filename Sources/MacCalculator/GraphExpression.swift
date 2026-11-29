import Foundation

/// A bounded, compiled real-valued expression. Evaluation never executes user code.
struct GraphExpression: Sendable {
    enum AngleUnit: String, Codable, Hashable, Sendable { case radians, degrees }
    enum ExpressionError: Error, LocalizedError {
        case invalid(String)
        var errorDescription: String? {
            if case .invalid(let message) = self { return message }
            return "Invalid expression"
        }
    }
    fileprivate indirect enum Node: Sendable {
        case number(Double), variable(String), unary(Character, Node), binary(Character, Node, Node), function(String, [Node]), factorial(Node)
        var variables: Set<String> {
            switch self {
            case .number: return []
            case .variable(let name): return [name]
            case .unary(_, let n), .factorial(let n): return n.variables
            case .binary(_, let a, let b): return a.variables.union(b.variables)
            case .function(_, let nodes): return nodes.reduce(into: Set<String>()) { $0.formUnion($1.variables) }
            }
        }
    }
    fileprivate let root: Node
    let source: String
    var variables: Set<String> { root.variables }

    init(_ source: String) throws {
        guard source.unicodeScalars.count <= 512 else { throw ExpressionError.invalid("Expression is too long") }
        let normalized = source.replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/").replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "π", with: "pi").replacingOccurrences(of: "²", with: "^2")
            .replacingOccurrences(of: "³", with: "^3")
        self.source = normalized
        var parser = try Parser(normalized)
        root = try parser.parse()
    }
    fileprivate init(root: Node, source: String) { self.root = root; self.source = source }

    func evaluate(x: Double, y: Double = 0, variables: [String: Double] = [:], angleUnit: AngleUnit = .radians) -> Double? {
        guard x.isFinite, y.isFinite else { return nil }
        let result = Self.value(root, x: x, y: y, parameters: variables, unit: angleUnit)
        return result.isFinite ? result : nil
    }

    func substituting(_ values: [String: Double]) -> GraphExpression {
        let node = Self.rewrite(root) { name in values[name].map(Node.number) ?? .variable(name) }
        return GraphExpression(root: node, source: Self.render(node))
    }

    func replacingVariable(_ name: String, with replacement: String) -> GraphExpression {
        let node = Self.rewrite(root) { .variable($0 == name ? replacement : $0) }
        return GraphExpression(root: node, source: Self.render(node))
    }

    private static func rewrite(_ node: Node, variable: (String) -> Node) -> Node {
        switch node {
        case .number: return node
        case .variable(let name): return variable(name)
        case .unary(let op,let n): return .unary(op,rewrite(n,variable:variable))
        case .factorial(let n): return .factorial(rewrite(n,variable:variable))
        case .binary(let op,let a,let b): return .binary(op,rewrite(a,variable:variable),rewrite(b,variable:variable))
        case .function(let name,let args): return .function(name,args.map { rewrite($0,variable:variable) })
        }
    }
    private static func render(_ node: Node) -> String {
        switch node {
        case .number(let n): return String(n)
        case .variable(let name): return name
        case .unary(let op,let n): return "(" + String(op) + render(n) + ")"
        case .factorial(let n): return "(" + render(n) + ")!"
        case .binary(let op,let a,let b): return "(" + render(a) + String(op) + render(b) + ")"
        case .function(let name,let args): return name + "(" + args.map(render).joined(separator:",") + ")"
        }
    }

    static func difference(_ lhs: GraphExpression, _ rhs: GraphExpression) -> GraphExpression {
        GraphExpression(root: .binary("-", lhs.root, rhs.root), source: "(\(lhs.source))-(\(rhs.source))")
    }

    /// Ascending coefficients, only when the expression is provably a polynomial of degree <= 12.
    func polynomialCoefficients(variable: String = "x", variables: [String: Double] = [:], angleUnit: AngleUnit = .radians) -> [Double]? {
        Self.polynomial(root, variable: variable, parameters: variables, unit: angleUnit)
    }

    /// Direct rational forms expose polynomial numerator/denominator for analytic asymptotes.
    func rationalPolynomialCoefficients(variables: [String: Double] = [:], angleUnit: AngleUnit = .radians) -> (numerator: [Double], denominator: [Double])? {
        if case .binary("/", let a, let b) = root,
           let numerator = Self.polynomial(a, variable: "x", parameters: variables, unit: angleUnit),
           let denominator = Self.polynomial(b, variable: "x", parameters: variables, unit: angleUnit) {
            return (numerator, denominator)
        }
        return nil
    }

    /// Exact known period for simple linear-argument trigonometric expressions and compatible sums/products.
    func knownPeriod(variables: [String: Double] = [:], angleUnit: AngleUnit = .radians) -> Double? {
        Self.period(root, parameters: variables, unit: angleUnit)
    }

    private static let arities: [String: ClosedRange<Int>] = [
        "sin":1...1,"cos":1...1,"tan":1...1,"sec":1...1,"csc":1...1,"cot":1...1,
        "asin":1...1,"acos":1...1,"atan":1...1,"asec":1...1,"acsc":1...1,"acot":1...1,
        "sinh":1...1,"cosh":1...1,"tanh":1...1,"sech":1...1,"csch":1...1,"coth":1...1,
        "asinh":1...1,"acosh":1...1,"atanh":1...1,"asech":1...1,"acsch":1...1,"acoth":1...1,
        "sqrt":1...1,"cbrt":1...1,"abs":1...1,"ln":1...1,"log":1...2,"log10":1...1,"log2":1...1,
        "exp":1...1,"floor":1...1,"ceil":1...1,"round":1...1,"trunc":1...1,"sign":1...1,
        "min":2...8,"max":2...8,"pow":2...2,"root":2...2,"atan2":2...2
    ]
    private static func value(_ node: Node, x: Double, y: Double, parameters: [String: Double], unit: AngleUnit) -> Double {
        func eval(_ n: Node) -> Double { value(n, x: x, y: y, parameters: parameters, unit: unit) }
        switch node {
        case .number(let n): return n
        case .variable(let name): return name == "x" ? x : name == "y" ? y : parameters[name] ?? .nan
        case .unary(let op, let n): let v = eval(n); return op == "-" ? -v : v
        case .factorial(let n):
            let v = eval(n)
            guard v.isFinite, v >= 0, v <= 170, v.rounded() == v else { return .nan }
            return v < 2 ? 1 : (2...Int(v)).reduce(1.0) { $0 * Double($1) }
        case .binary(let op, let a, let b):
            let lhs = eval(a), rhs = eval(b)
            guard lhs.isFinite, rhs.isFinite else { return .nan }
            switch op {
            case "+": return lhs + rhs
            case "-": return lhs - rhs
            case "*": return lhs * rhs
            case "/": return rhs == 0 ? .nan : lhs / rhs
            case "%": return rhs == 0 ? .nan : lhs.truncatingRemainder(dividingBy: rhs)
            default: return pow(lhs, rhs)
            }
        case .function(let name, let arguments):
            let args = arguments.map(eval)
            guard args.allSatisfy(\.isFinite), let a = args.first else { return .nan }
            let rad = unit == .degrees ? a * .pi / 180 : a
            let inverseFactor = unit == .degrees ? 180 / Double.pi : 1
            func reciprocal(_ v: Double) -> Double { abs(v) < 1e-14 ? .nan : 1 / v }
            switch name {
            case "sin": return sin(rad)
            case "cos": return cos(rad)
            case "tan": return abs(cos(rad)) < 1e-14 ? .nan : tan(rad)
            case "sec": return reciprocal(cos(rad))
            case "csc": return reciprocal(sin(rad))
            case "cot": return abs(sin(rad)) < 1e-14 ? .nan : cos(rad) / sin(rad)
            case "asin": return asin(a) * inverseFactor
            case "acos": return acos(a) * inverseFactor
            case "atan": return atan(a) * inverseFactor
            case "asec": return a == 0 ? .nan : acos(1/a) * inverseFactor
            case "acsc": return a == 0 ? .nan : asin(1/a) * inverseFactor
            case "acot": return atan2(1, a) * inverseFactor
            case "sinh": return sinh(a)
            case "cosh": return cosh(a)
            case "tanh": return tanh(a)
            case "sech": return 1 / cosh(a)
            case "csch": return a == 0 ? .nan : 1 / sinh(a)
            case "coth": return a == 0 ? .nan : cosh(a) / sinh(a)
            case "asinh": return asinh(a)
            case "acosh": return acosh(a)
            case "atanh": return atanh(a)
            case "asech": return a <= 0 ? .nan : acosh(1/a)
            case "acsch": return a == 0 ? .nan : asinh(1/a)
            case "acoth": return abs(a) <= 1 ? .nan : atanh(1/a)
            case "sqrt": return a < 0 ? .nan : sqrt(a)
            case "cbrt": return cbrt(a)
            case "abs": return abs(a)
            case "ln": return a <= 0 ? .nan : log(a)
            case "log":
                guard a > 0 else { return .nan }
                if args.count == 1 { return log10(a) }
                let base = args[1]
                return base > 0 && base != 1 ? log(a) / log(base) : .nan
            case "log10": return a <= 0 ? .nan : log10(a)
            case "log2": return a <= 0 ? .nan : log2(a)
            case "exp": return exp(a)
            case "floor": return floor(a)
            case "ceil": return ceil(a)
            case "round": return a.rounded()
            case "trunc": return a.rounded(.towardZero)
            case "sign": return a == 0 ? 0 : a > 0 ? 1 : -1
            case "min": return args.min() ?? .nan
            case "max": return args.max() ?? .nan
            case "pow": return pow(a, args[1])
            case "root":
                let degree = args[1]
                guard degree != 0 else { return .nan }
                if a < 0 {
                    guard degree.rounded() == degree, abs(degree).truncatingRemainder(dividingBy: 2) == 1 else { return .nan }
                    return -pow(-a, 1/degree)
                }
                return pow(a, 1/degree)
            case "atan2": return atan2(a, args[1]) * inverseFactor
            default: return .nan
            }
        }
    }

    private static func polynomial(_ node: Node, variable: String, parameters: [String: Double], unit: AngleUnit = .radians) -> [Double]? {
        if !node.variables.contains(variable) {
            let n = value(node, x: parameters["x"] ?? 0, y: parameters["y"] ?? 0, parameters: parameters, unit: unit)
            // An unbound coordinate is not a polynomial coefficient.
            guard node.variables.allSatisfy({ parameters[$0] != nil }), n.isFinite else { return nil }
            return [n]
        }
        func trim(_ p: [Double]) -> [Double]? {
            guard p.count <= 13, p.allSatisfy(\.isFinite) else { return nil }
            var result = p
            while result.count > 1 && result.last == 0 { result.removeLast() }
            return result
        }
        func multiply(_ a: [Double], _ b: [Double]) -> [Double]? {
            guard a.count + b.count - 1 <= 13 else { return nil }
            var result = Array(repeating: 0.0, count: a.count + b.count - 1)
            for i in a.indices { for j in b.indices { result[i+j] += a[i] * b[j] } }
            return trim(result)
        }
        switch node {
        case .variable(let name): return name == variable ? [0,1] : nil
        case .unary(let op, let n): return polynomial(n, variable: variable, parameters: parameters, unit: unit)?.map { op == "-" ? -$0 : $0 }
        case .binary(let op, let lhs, let rhs):
            guard let a = polynomial(lhs, variable: variable, parameters: parameters, unit: unit), let b = polynomial(rhs, variable: variable, parameters: parameters, unit: unit) else { return nil }
            switch op {
            case "+", "-":
                var result = Array(repeating: 0.0, count: max(a.count,b.count))
                for i in a.indices { result[i] += a[i] }
                for i in b.indices { result[i] += op == "+" ? b[i] : -b[i] }
                return trim(result)
            case "*": return multiply(a,b)
            case "/": return b.count == 1 && b[0] != 0 ? trim(a.map { $0 / b[0] }) : nil
            case "^":
                guard b.count == 1, b[0] >= 0, b[0] <= 12, b[0].rounded() == b[0] else { return nil }
                var result = [1.0]
                for _ in 0..<Int(b[0]) { guard let next = multiply(result,a) else { return nil }; result = next }
                return result
            default: return nil
            }
        default: return nil
        }
    }
    private static func period(_ node: Node, parameters: [String: Double], unit: AngleUnit) -> Double? {
        switch node {
        case .unary(_, let n): return period(n, parameters: parameters, unit: unit)
        case .function(let name, let args):
            guard ["sin","cos","tan","sec","csc","cot"].contains(name),
                  let p = polynomial(args[0], variable: "x", parameters: parameters, unit: unit), p.count == 2, p[1] != 0 else { return nil }
            let full = unit == .degrees ? 360.0 : 2 * .pi
            return (["tan","cot"].contains(name) ? full/2 : full) / abs(p[1])
        case .binary(let op, let a, let b):
            if op == "^", case .function(let name,_) = a, ["sin","cos"].contains(name),
               let exponent = polynomial(b,variable:"x",parameters:parameters,unit:unit), exponent.count==1,
               exponent[0]>0,exponent[0].rounded()==exponent[0],exponent[0].truncatingRemainder(dividingBy:2)==0,
               let base=period(a,parameters:parameters,unit:unit) { return base/2 }
            let pa = period(a, parameters: parameters, unit: unit), pb = period(b, parameters: parameters, unit: unit)
            if !a.variables.contains("x") { return pb }
            if !b.variables.contains("x") { return pa }
            guard let pa, let pb else { return nil }
            let longer = max(pa,pb), shorter = min(pa,pb), ratio = longer / shorter
            return abs(ratio - ratio.rounded()) < 1e-10 ? longer : nil
        default: return nil
        }
    }

    private struct Parser {
        enum Token { case number(Double), identifier(String), symbol(Character), end }
        var tokens: [Token] = []
        var index = 0
        var depth = 0
        var token: Token { tokens[index] }
        init(_ text: String) throws {
            let chars = Array(text)
            var i = 0
            while i < chars.count {
                let c = chars[i]
                if c.isWhitespace { i += 1; continue }
                if (c >= "0" && c <= "9") || c == "." {
                    let start = i; i += 1
                    while i < chars.count && ((chars[i] >= "0" && chars[i] <= "9") || chars[i] == ".") { i += 1 }
                    if i < chars.count && (chars[i] == "e" || chars[i] == "E") {
                        var end = i + 1
                        if end < chars.count && (chars[end] == "+" || chars[end] == "-") { end += 1 }
                        let first = end
                        while end < chars.count && chars[end] >= "0" && chars[end] <= "9" { end += 1 }
                        if end > first { i = end }
                    }
                    guard let n = Double(String(chars[start..<i])), n.isFinite else { throw ExpressionError.invalid("Invalid number") }
                    tokens.append(.number(n))
                } else if c.isASCII && c.isLetter {
                    let start = i; i += 1
                    while i < chars.count && chars[i].isASCII && chars[i].isLetter { i += 1 }
                    // log10/log2 are function names, not implicit products.
                    if String(chars[start..<i]).lowercased() == "log" {
                        if i+1 < chars.count && chars[i] == "1" && chars[i+1] == "0" { i += 2 }
                        else if i < chars.count && chars[i] == "2" { i += 1 }
                    }
                    let name = String(chars[start..<i]).lowercased()
                    if name == "xy" { tokens.append(.identifier("x")); tokens.append(.identifier("y")) }
                    else { tokens.append(.identifier(name)) }
                } else if "+-*/%^!(),".contains(c) { tokens.append(.symbol(c)); i += 1 }
                else { throw ExpressionError.invalid("Unexpected character ‘\(c)’") }
                guard tokens.count <= 1024 else { throw ExpressionError.invalid("Expression is too complex") }
            }
            tokens.append(.end)
        }
        mutating func parse() throws -> Node {
            let result = try addition()
            guard case .end = token else { throw ExpressionError.invalid("Unexpected input") }
            return result
        }
        mutating func addition() throws -> Node {
            var n = try multiplication()
            while let op = symbolValue, op == "+" || op == "-" { advance(); n = .binary(op,n,try multiplication()) }
            return n
        }
        mutating func multiplication() throws -> Node {
            var n = try signed()
            while true {
                if let op = symbolValue, op == "*" || op == "/" || op == "%" { advance(); n = .binary(op,n,try signed()) }
                else if startsPrimary { n = .binary("*",n,try signed()) }
                else { return n }
            }
        }
        mutating func signed() throws -> Node {
            depth += 1; defer { depth -= 1 }
            guard depth <= 64 else { throw ExpressionError.invalid("Expression is nested too deeply") }
            if let op = symbolValue, op == "+" || op == "-" { advance(); return .unary(op,try signed()) }
            return try power()
        }
        mutating func power() throws -> Node {
            var n = try primary()
            while consumeSymbol("!") { n = .factorial(n) }
            if consumeSymbol("^") { n = .binary("^",n,try signed()) }
            return n
        }
        mutating func primary() throws -> Node {
            switch token {
            case .number(let n): advance(); return .number(n)
            case .identifier(let name):
                advance()
                if name == "pi" { return .number(.pi) }
                if name == "e" { return .number(M_E) }
                if name.count == 1 { return .variable(name) }
                guard let arity = GraphExpression.arities[name] else { throw ExpressionError.invalid("Unknown name ‘\(name)’") }
                guard consumeSymbol("(") else { throw ExpressionError.invalid("Function ‘\(name)’ needs parentheses") }
                var args: [Node] = []
                if symbolValue != ")" {
                    repeat { args.append(try addition()); guard args.count <= arity.upperBound else { throw ExpressionError.invalid("Too many function arguments") } } while consumeSymbol(",")
                }
                guard consumeSymbol(")") else { throw ExpressionError.invalid("Missing closing parenthesis") }
                guard arity.contains(args.count) else { throw ExpressionError.invalid("Wrong number of function arguments") }
                return .function(name,args)
            case .symbol("("):
                advance(); let n = try addition()
                guard consumeSymbol(")") else { throw ExpressionError.invalid("Missing closing parenthesis") }
                return n
            default: throw ExpressionError.invalid("Expected a number, variable, or function")
            }
        }
        var symbolValue: Character? { if case .symbol(let c) = token { return c }; return nil }
        var startsPrimary: Bool { switch token { case .number, .identifier: return true; case .symbol("("): return true; default: return false } }
        mutating func advance() { if index < tokens.count - 1 { index += 1 } }
        mutating func consumeSymbol(_ c: Character) -> Bool { guard symbolValue == c else { return false }; advance(); return true }
    }
}
