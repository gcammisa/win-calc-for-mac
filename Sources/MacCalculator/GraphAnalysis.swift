import Foundation

/// Bounded real-domain analysis. Unless algebraically recognized, results are numerical
/// observations restricted to xRange, never claims about the entire real line.
enum GraphAnalysis {
    enum FeatureKind: String, Sendable { case minimum, maximum, inflection }
    struct Feature: Sendable { let x: Double; let y: Double; let kind: FeatureKind }
    enum Direction: String, Sendable { case increasing, decreasing, constant }
    struct MonotonicInterval: Sendable { let range: ClosedRange<Double>; let direction: Direction }
    struct Report: Sendable {
        var roots: [Double] = []
        var yIntercept: Double?
        var extrema: [Feature] = []
        var inflections: [Feature] = []
        var verticalAsymptotes: [Double] = []
        var horizontalAsymptotes: [Double] = []
        var obliqueAsymptote: (slope: Double, intercept: Double)?
        var domainIntervals: [ClosedRange<Double>] = []
        var monotonicity: [MonotonicInterval] = []
        var parity: String?
        var period: Double?
        var sampledRange: ClosedRange<Double>?
        var zeroIntervals: [ClosedRange<Double>] = []
        var isZeroFunction = false
        let isNumerical = true
    }

    static func analyze(_ expression: GraphExpression, xRange: ClosedRange<Double>, variables: [String: Double] = [:], angleUnit: GraphExpression.AngleUnit = .radians) -> Report {
        var report = Report()
        guard valid(xRange), !expression.variables.contains("y") else { return report }
        let f: (Double) -> Double? = { expression.evaluate(x: $0, variables: variables, angleUnit: angleUnit) }
        let count = 1024, span = xRange.upperBound - xRange.lowerBound, dx = span / Double(count)
        let xs = (0...count).map { xRange.lowerBound + Double($0) * dx }
        let ys = xs.map(f)
        report.yIntercept = f(0)
        report.period = expression.knownPeriod(variables: variables, angleUnit: angleUnit)
        let finiteYs = ys.compactMap { $0 }
        if let low = finiteYs.min(), let high = finiteYs.max() { report.sampledRange = low...high }
        var currentStart: Double?
        for i in xs.indices {
            if ys[i] != nil {
                if currentStart == nil {
                    currentStart = i > 0 ? domainEdge(f, finite: xs[i], invalid: xs[i-1]) : xs[i]
                }
            } else if let start = currentStart {
                let end = domainEdge(f, finite: xs[max(0,i-1)], invalid: xs[i])
                if start <= end { report.domainIntervals.append(start...end) }
                currentStart = nil
            }
        }
        if let start = currentStart { report.domainIntervals.append(start...xRange.upperBound) }

        let polynomial = expression.polynomialCoefficients(variables: variables,angleUnit: angleUnit)
        var critical: [Double] = []
        if let polynomial {
            report.isZeroFunction = polynomial.count == 1 && polynomial[0] == 0
            if !report.isZeroFunction { report.roots = polynomialRoots(polynomial, in: xRange) }
            else { report.zeroIntervals = [xRange] }
            critical = polynomialRoots(differentiate(polynomial), in: xRange)
            let secondRoots = polynomialRoots(differentiate(differentiate(polynomial)), in: xRange)
            for x in secondRoots where x > xRange.lowerBound && x < xRange.upperBound {
                let h = max(span * 1e-5, 1e-6)
                let second = differentiate(differentiate(polynomial))
                if evaluate(second,x-h) * evaluate(second,x+h) < 0, let y = f(x) { report.inflections.append(Feature(x:x,y:y,kind:.inflection)) }
            }
        } else {
            var zeroStart: Double?
            for i in xs.indices {
                if let y = ys[i], y == 0 {
                    if zeroStart == nil { zeroStart = xs[i] }
                } else if let start = zeroStart {
                    if xs[max(0,i-1)] > start { report.zeroIntervals.append(start...xs[i-1]) }
                    else { report.roots.append(start) }
                    zeroStart = nil
                }
                if i > 0, let a = ys[i-1], let b = ys[i], a != 0, b != 0, (a < 0) != (b < 0) {
                    if let root = bisect(f, left: xs[i-1], right: xs[i]) { report.roots.append(root) }
                    else if let pole = poleCandidate(f, left: xs[i-1], right: xs[i]) { report.verticalAsymptotes.append(pole) }
                }
            }
            if let start = zeroStart {
                if start < xRange.upperBound { report.zeroIntervals.append(start...xRange.upperBound) } else { report.roots.append(start) }
            }
            for i in 1..<count {
                guard let a = ys[i-1], let b = ys[i], let c = ys[i+1] else {
                    if ys[i] == nil, let pole = poleCandidate(f,left:xs[i-1],right:xs[i+1]) { report.verticalAsymptotes.append(pole) }
                    continue
                }
                if (b < a && b < c) || (b > a && b > c) {
                    let minimize = b < a && b < c
                    if let x = extremum(f, left:xs[i-1], right:xs[i+1], minimize:minimize) {
                        critical.append(x)
                        if let value = f(x), let before = f(x-dx/8), let after = f(x+dx/8),
                           abs(value) <= 32 * Double.ulpOfOne * max(abs(before),abs(after)) {
                            report.roots.append(x)
                        }
                    }
                }
                let leftCurvature = secondDerivative(f, at:xs[i-1], h:dx/4)
                let rightCurvature = secondDerivative(f, at:xs[i+1], h:dx/4)
                if let leftCurvature, let rightCurvature, leftCurvature * rightCurvature < 0,
                   let point = bisect({ secondDerivative(f,at:$0,h:dx/8) },left:xs[i-1],right:xs[i+1]),
                   let y = f(point), !report.inflections.contains(where: { abs($0.x-point) < dx*2 }) {
                    report.inflections.append(Feature(x:point,y:y,kind:.inflection))
                }
            }
        }

        for x in unique(critical, tolerance: max(1e-8,span*1e-7)) where x > xRange.lowerBound && x < xRange.upperBound {
            let h = max(span * 1e-5, 1e-6)
            guard let y = f(x), let a = f(x-h), let b = f(x+h) else { continue }
            if y < a && y < b { report.extrema.append(Feature(x:x,y:y,kind:.minimum)) }
            else if y > a && y > b { report.extrema.append(Feature(x:x,y:y,kind:.maximum)) }
        }
        if let rational = expression.rationalPolynomialCoefficients(variables: variables,angleUnit: angleUnit) {
            for pole in polynomialRoots(rational.denominator, in:xRange) {
                // Common zeros may be removable holes; do not label them as poles.
                if vanishingOrder(rational.denominator,at:pole) > vanishingOrder(rational.numerator,at:pole) { report.verticalAsymptotes.append(pole) }
            }
            let n = rational.numerator, d = rational.denominator
            if d.count > 1, let leading = d.last, leading != 0 {
                if n.count < d.count { report.horizontalAsymptotes = [0] }
                else if n.count == d.count { report.horizontalAsymptotes = [n.last! / leading] }
                else if n.count == d.count+1 {
                    let slope = n.last! / leading
                    let intercept = (n[n.count-2] - slope*d[d.count-2]) / leading
                    report.obliqueAsymptote = (slope,intercept)
                }
            }
        }
        // Find one-sided divergence at sampled domain edges (e.g. ln(x)).
        for i in 1...count where (ys[i] == nil) != (ys[i-1] == nil) {
            let finite = ys[i] != nil ? xs[i] : xs[i-1], invalid = ys[i] == nil ? xs[i] : xs[i-1]
            let edge = domainEdge(f,finite:finite,invalid:invalid)
            let direction = finite > invalid ? 1.0 : -1.0
            if let near = f(edge + direction * dx * 1e-7), let far = f(edge + direction * dx * 0.1),
               abs(near) > abs(far) + 8, abs(near) > 12 {
                report.verticalAsymptotes.append(edge)
            }
        }
        report.roots = unique(report.roots.filter { f($0) != nil },tolerance:max(1e-8,span*1e-7))
        report.verticalAsymptotes = unique(report.verticalAsymptotes,tolerance:max(dx*0.25,1e-8))
        let poles = report.verticalAsymptotes
        report.extrema.removeAll { feature in poles.contains { abs($0-feature.x) < dx/2 } }
        report.inflections.removeAll { feature in poles.contains { abs($0-feature.x) < dx/2 } }
        // Split finite-domain samples at numerically detected poles.
        for pole in report.verticalAsymptotes {
            report.domainIntervals = report.domainIntervals.flatMap { interval -> [ClosedRange<Double>] in
                guard pole > interval.lowerBound, pole < interval.upperBound else { return [interval] }
                return [interval.lowerBound...pole.nextDown,pole.nextUp...interval.upperBound]
            }
        }
        for interval in report.domainIntervals {
            let points = unique([interval.lowerBound,interval.upperBound] + critical.filter { interval.contains($0) },tolerance:1e-10)
            guard points.count > 1 else { continue }
            for i in 1..<points.count {
                let range = points[i-1]...points[i]
                let middle = range.lowerBound + (range.upperBound-range.lowerBound)/2
                guard let slope = derivative(expression,at:middle,variables:variables,angleUnit:angleUnit) else { continue }
                let direction: Direction = abs(slope) < 1e-8 ? .constant : slope > 0 ? .increasing : .decreasing
                report.monotonicity.append(MonotonicInterval(range:range,direction:direction))
            }
        }
        let radius = min(max(abs(xRange.lowerBound),abs(xRange.upperBound)),1000)
        if radius > 0 {
            var even = true, odd = true, pairs = 0
            for i in 1...24 {
                let x = radius * (Double(i)-0.37) / 24
                let a = f(x), b = f(-x)
                if (a == nil) != (b == nil) { even = false; odd = false; break }
                guard let a, let b else { continue }
                pairs += 1
                even = even && abs(a-b) <= 1e-8 * max(1,abs(a),abs(b))
                odd = odd && abs(a+b) <= 1e-8 * max(1,abs(a),abs(b))
            }
            if pairs >= 8 { report.parity = even && odd ? "Even and odd" : even ? "Even" : odd ? "Odd" : nil }
        }
        return report
    }

    static func derivative(_ expression: GraphExpression, at x: Double, variables: [String:Double] = [:], angleUnit: GraphExpression.AngleUnit = .radians) -> Double? {
        guard x.isFinite else { return nil }
        if let polynomial = expression.polynomialCoefficients(variables:variables,angleUnit:angleUnit) {
            let value = evaluate(differentiate(polynomial),x)
            return value.isFinite ? value : nil
        }
        let h = max(1e-5,abs(x)*1e-5)
        let f: (Double)->Double? = { expression.evaluate(x:$0,variables:variables,angleUnit:angleUnit) }
        guard f(x) != nil, let a=f(x-h), let b=f(x+h), let c=f(x-h/2), let d=f(x+h/2) else { return nil }
        let coarse=(b-a)/(2*h), fine=(d-c)/h
        guard fine.isFinite, abs(coarse-fine) < 1e-3*max(1,abs(fine)) else { return nil }
        return (4*fine-coarse)/3
    }

    /// Adaptive Simpson quadrature, rejecting intervals that cross undefined points
    /// or fail convergence; it never returns a Cauchy principal value for a pole.
    static func integral(_ expression: GraphExpression, from start:Double, to end:Double, variables:[String:Double] = [:], angleUnit:GraphExpression.AngleUnit = .radians) -> Double? {
        guard start.isFinite,end.isFinite,abs(end-start) <= 1e9 else { return nil }
        let f: (Double)->Double? = { expression.evaluate(x:$0,variables:variables,angleUnit:angleUnit) }
        if start == end { return f(start) == nil ? nil : 0 }
        let lower=min(start,end), upper=max(start,end)
        // A preliminary pass catches holes/poles before a quadrature node can skip them.
        for i in 0...256 { guard f(lower+(upper-lower)*Double(i)/256) != nil else { return nil } }
        guard let a=f(lower),let b=f(upper),let m=f((lower+upper)/2) else { return nil }
        var evaluations=0
        func integrate(_ l:Double,_ r:Double,_ fa:Double,_ fm:Double,_ fb:Double,_ whole:Double,_ tolerance:Double,_ depth:Int)->Double? {
            evaluations += 2
            guard evaluations <= 30_000 else { return nil }
            let mid=(l+r)/2
            guard let flm=f((l+mid)/2),let frm=f((mid+r)/2) else { return nil }
            let left=(mid-l)*(fa+4*flm+fm)/6, right=(r-mid)*(fm+4*frm+fb)/6
            let delta=left+right-whole
            guard delta.isFinite else { return nil }
            if abs(delta) <= 15*tolerance { return left+right+delta/15 }
            guard depth > 0 else { return nil }
            guard let vl=integrate(l,mid,fa,flm,fm,left,tolerance/2,depth-1),let vr=integrate(mid,r,fm,frm,fb,right,tolerance/2,depth-1) else { return nil }
            return vl+vr
        }
        let whole=(upper-lower)*(a+4*m+b)/6
        guard let result=integrate(lower,upper,a,m,b,whole,1e-8*max(1,abs(whole)),18),result.isFinite else { return nil }
        return start < end ? result : -result
    }

    private static func valid(_ range:ClosedRange<Double>)->Bool {
        range.lowerBound.isFinite && range.upperBound.isFinite && range.upperBound>range.lowerBound && range.upperBound-range.lowerBound <= 1e9
    }
    private static func evaluate(_ p:[Double],_ x:Double)->Double { p.reversed().reduce(0) { $0*x+$1 } }
    private static func isPolynomialZero(_ p:[Double],at x:Double)->Bool {
        let scale=p.enumerated().reduce(0.0) { $0 + abs($1.element)*pow(abs(x),Double($1.offset)) }
        return scale.isFinite && abs(evaluate(p,x)) <= 32*Double.ulpOfOne*scale
    }
    private static func vanishingOrder(_ p:[Double],at x:Double)->Int {
        var coefficients=p,order=0
        while isPolynomialZero(coefficients,at:x) {
            if coefficients.count<=1 { return Int.max }
            coefficients=differentiate(coefficients)
            order += 1
        }
        return order
    }
    private static func differentiate(_ p:[Double])->[Double] { p.count < 2 ? [0] : (1..<p.count).map { Double($0)*p[$0] } }
    private static func polynomialRoots(_ coefficients:[Double],in range:ClosedRange<Double>)->[Double] {
        var p=coefficients
        while p.count>1 && p.last==0 { p.removeLast() }
        guard p.count>1 else { return [] }
        let coefficientScale=p.map(abs).max() ?? 1
        if coefficientScale>0 { p=p.map { $0/coefficientScale } }
        if p.count==2 { let x = -p[0]/p[1]; return x.isFinite && range.contains(x) ? [x] : [] }
        if p.count == 3 {
            let a=p[2],b=p[1],c=p[0]
            var discriminant=b*b-4*a*c
            let error=8*Double.ulpOfOne*(abs(b*b)+abs(4*a*c))
            if discriminant<0 && abs(discriminant)<=error { discriminant=0 }
            guard discriminant>=0,discriminant.isFinite else { return [] }
            let root=sqrt(discriminant)
            if root==0 { let x = -b/(2*a); return range.contains(x) ? [x] : [] }
            let q = -0.5*(b+(b>=0 ? root : -root))
            let roots = q==0 ? [(-b-root)/(2*a),(-b+root)/(2*a)] : [q/a,c/q]
            return unique(roots.filter { range.contains($0) },tolerance:1e-10)
        }
        let stationary=polynomialRoots(differentiate(p),in:range)
        let points=unique([range.lowerBound]+stationary+[range.upperBound],tolerance:1e-12)
        var roots=points.filter { isPolynomialZero(p,at:$0) }
        for i in 1..<points.count {
            let a=points[i-1],b=points[i],fa=evaluate(p,a),fb=evaluate(p,b)
            if fa*fb<0,let root=bisect({ evaluate(p,$0) },left:a,right:b) { roots.append(root) }
        }
        return unique(roots,tolerance:1e-7)
    }
    private static func bisect(_ f:(Double)->Double?,left:Double,right:Double)->Double? {
        guard let fa=f(left),let fb=f(right) else { return nil }
        if fa==0 { return left }; if fb==0 { return right }
        guard (fa<0) != (fb<0) else { return nil }
        var l=left,r=right,fl=fa
        for _ in 0..<70 {
            let m=l+(r-l)/2
            guard let fm=f(m) else { return nil }
            if fm==0 { return m }
            if (fl<0) != (fm<0) { r=m } else { l=m;fl=fm }
            if r-l <= 1e-12*max(1,abs(m)) { break }
        }
        let mid=l+(r-l)/2
        guard let y=f(mid),abs(y)<=1e-6*max(abs(fa),abs(fb)) else { return nil }
        return mid
    }
    private static func extremum(_ f:(Double)->Double?,left:Double,right:Double,minimize:Bool)->Double? {
        var l=left,r=right
        let ratio=(sqrt(5.0)-1)/2
        for _ in 0..<50 {
            let a=r-ratio*(r-l),b=l+ratio*(r-l)
            guard let fa=f(a),let fb=f(b) else { return nil }
            if minimize ? fa<fb : fa>fb { r=b } else { l=a }
        }
        return (l+r)/2
    }
    private static func domainEdge(_ f:(Double)->Double?,finite:Double,invalid:Double)->Double {
        var a=finite,b=invalid
        for _ in 0..<40 { let m=a+(b-a)/2; if f(m) != nil { a=m } else { b=m } }
        return a
    }
    private static func poleCandidate(_ f:(Double)->Double?,left:Double,right:Double)->Double? {
        guard let fa=f(left),let fb=f(right) else { return nil }
        var l=left,r=right,fl=fa
        for _ in 0..<45 {
            let mid=l+(r-l)/2
            if let fm=f(mid) {
                if (fl<0) != (fm<0) { r=mid } else { l=mid;fl=fm }
            } else { l=mid.nextDown;r=mid.nextUp;break }
        }
        let point=l+(r-l)/2,h=max((right-left)*1e-7,abs(point)*1e-12,1e-12)
        guard let a=f(point-h),let b=f(point+h),max(abs(a),abs(b)) > 16*max(abs(fa),abs(fb)) else { return nil }
        return point
    }
    private static func secondDerivative(_ f:(Double)->Double?,at x:Double,h:Double)->Double? {
        guard let a=f(x-h),let b=f(x),let c=f(x+h) else { return nil }
        let value=(a-2*b+c)/(h*h)
        return value.isFinite ? value : nil
    }
    private static func unique(_ values:[Double],tolerance:Double)->[Double] {
        var result:[Double]=[]
        for value in values.filter(\.isFinite).sorted() where result.last.map({ abs($0-value)>tolerance }) ?? true { result.append(value) }
        return result
    }
}
