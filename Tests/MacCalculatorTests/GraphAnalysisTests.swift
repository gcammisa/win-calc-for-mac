import XCTest
@testable import MacCalculator

final class GraphAnalysisTests: XCTestCase {
    func testQuadraticRootsMinimumAndDerivative() throws {
        let expression=try GraphExpression("x^2-4")
        let report=GraphAnalysis.analyze(expression,xRange:-5...5)
        XCTAssertEqual(report.roots.count,2)
        XCTAssertEqual(report.roots[0],-2,accuracy:1e-6)
        XCTAssertEqual(report.roots[1],2,accuracy:1e-6)
        XCTAssertEqual(report.yIntercept,-4)
        XCTAssertEqual(report.extrema.count,1)
        XCTAssertEqual(report.extrema.first?.kind,.minimum)
        XCTAssertEqual(report.extrema.first!.x,0,accuracy:1e-6)
        XCTAssertEqual(report.parity,"Even")
        XCTAssertEqual(GraphAnalysis.derivative(expression,at:3),6)
        XCTAssertEqual(GraphAnalysis.integral(expression,from:0,to:2)!,-16.0/3,accuracy:1e-7)
    }
    func testRepeatedRootAndCubicInflection() throws {
        let repeated=GraphAnalysis.analyze(try GraphExpression("(x-0.123)^2"),xRange:-1...1)
        XCTAssertEqual(repeated.roots.count,1)
        XCTAssertEqual(repeated.roots[0],0.123,accuracy:1e-6)
        let cubic=GraphAnalysis.analyze(try GraphExpression("x^3"),xRange:-2...2)
        XCTAssertTrue(cubic.extrema.isEmpty)
        XCTAssertEqual(cubic.inflections.count,1)
        XCTAssertEqual(cubic.inflections.first!.x,0,accuracy:1e-6)
        XCTAssertEqual(cubic.parity,"Odd")
    }
    func testPolesAreNeverRootsAndIntegralsAcrossPolesFail() throws {
        let reciprocal=try GraphExpression("1/x")
        let report=GraphAnalysis.analyze(reciprocal,xRange:-2...2)
        XCTAssertTrue(report.roots.isEmpty)
        XCTAssertTrue(report.verticalAsymptotes.contains { abs($0)<1e-6 })
        XCTAssertEqual(report.horizontalAsymptotes,[0])
        XCTAssertNil(GraphAnalysis.integral(reciprocal,from:-1,to:1))
        XCTAssertNil(GraphAnalysis.integral(try GraphExpression("1/(x-0.1)"),from:-1,to:1))
        XCTAssertNil(GraphAnalysis.derivative(reciprocal,at:0))
        let evenPole=GraphAnalysis.analyze(try GraphExpression("1/(x-0.123)^2"),xRange:-2...2)
        XCTAssertTrue(evenPole.extrema.isEmpty)
        XCTAssertTrue(evenPole.verticalAsymptotes.contains { abs($0-0.123)<1e-6 })
        let tinyPole=GraphAnalysis.analyze(try GraphExpression("0.00000000000000000001/x"),xRange:-1...1)
        XCTAssertTrue(tinyPole.verticalAsymptotes.contains { abs($0)<1e-6 })
        XCTAssertTrue(tinyPole.roots.isEmpty)
    }
    func testDomainIntervalsTrigPeriodAndFiniteIntegral() throws {
        let squareRoot=GraphAnalysis.analyze(try GraphExpression("sqrt(x)"),xRange:-2...2)
        XCTAssertEqual(squareRoot.domainIntervals.count,1)
        XCTAssertGreaterThanOrEqual(squareRoot.domainIntervals[0].lowerBound,0)
        XCTAssertTrue(squareRoot.verticalAsymptotes.isEmpty)
        let sine=try GraphExpression("sin(x)")
        let report=GraphAnalysis.analyze(sine,xRange:-4...4)
        XCTAssertEqual(report.period!,2*Double.pi,accuracy:1e-10)
        XCTAssertEqual(GraphAnalysis.integral(sine,from:0,to:Double.pi)!,2,accuracy:1e-7)
        XCTAssertEqual(GraphAnalysis.derivative(sine,at:0)!,1,accuracy:1e-6)
    }
    func testParameterizedPolynomialAndRationalAsymptote() throws {
        let report=GraphAnalysis.analyze(try GraphExpression("a*x^2+b"),xRange:-4...4,variables:["a":2,"b":-8])
        XCTAssertEqual(report.roots.count,2)
        let rational=GraphAnalysis.analyze(try GraphExpression("(x^2+1)/(x-1)"),xRange:-3...3)
        XCTAssertEqual(rational.obliqueAsymptote!.slope,1,accuracy:1e-10)
        XCTAssertEqual(rational.obliqueAsymptote!.intercept,1,accuracy:1e-10)
        let hole=GraphAnalysis.analyze(try GraphExpression("x/x"),xRange:-2...2)
        XCTAssertTrue(hole.verticalAsymptotes.isEmpty)
        let partial=GraphAnalysis.analyze(try GraphExpression("x/x^2"),xRange:-2...2)
        XCTAssertTrue(partial.verticalAsymptotes.contains { abs($0)<1e-6 })
    }

    func testSmallPositiveValuesAreNotInventedRoots() throws {
        XCTAssertTrue(GraphAnalysis.analyze(try GraphExpression("x^2+0.000000000001"),xRange:-1...1).roots.isEmpty)
        XCTAssertTrue(GraphAnalysis.analyze(try GraphExpression("exp(x)"),xRange:-50 ... -20).roots.isEmpty)
        let large=GraphAnalysis.analyze(try GraphExpression("1e20*(x^2-2)"),xRange:-2...2)
        XCTAssertEqual(large.roots.count,2)
        let tiny=GraphAnalysis.analyze(try GraphExpression("1e-200*(x^2-2)"),xRange:-2...2)
        XCTAssertEqual(tiny.roots.count,2)
        XCTAssertTrue(GraphAnalysis.analyze(try GraphExpression("sin(x)^2+0.000000000001"),xRange:-1...1).roots.isEmpty)
        let tangent=GraphAnalysis.analyze(try GraphExpression("sin(x-0.123)^2"),xRange:-1...1)
        XCTAssertEqual(tangent.roots.count,1)
        XCTAssertEqual(tangent.roots.first!,0.123,accuracy:1e-6)
    }
}
