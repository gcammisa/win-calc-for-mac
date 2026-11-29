import XCTest
@testable import MacCalculator

final class GraphRelationTests: XCTestCase {
    func testBareExpressionAndReversedExplicitEquations() throws {
        XCTAssertEqual(try GraphRelation("x^2").explicitY?.evaluate(x:3),9)
        XCTAssertEqual(try GraphRelation("x^2 = y").explicitY?.evaluate(x:3),9)
        XCTAssertEqual(try GraphRelation("x = y^2").explicitX?.evaluate(x:0,y:3),9)
        XCTAssertNil(try GraphRelation("x^2+y^2=9").explicitY)
    }
    func testImplicitCircleAndBoundaryResidual() throws {
        let circle=try GraphRelation("x^2 + y^2 = 9")
        XCTAssertEqual(circle.contains(x:3,y:0),true)
        XCTAssertEqual(circle.contains(x:2,y:2),false)
        XCTAssertEqual(circle.boundaries.first?.evaluate(x:0,y:3),0)
        XCTAssertFalse(circle.isInequality)
    }
    func testChainedAndUnicodeInequalitiesWithParameters() throws {
        let interval=try GraphRelation("-2 < x ≤ a")
        XCTAssertEqual(interval.variables,Set(["a"]))
        XCTAssertEqual(interval.contains(x:-2,y:0,variables:["a":3]),false)
        XCTAssertEqual(interval.contains(x:3,y:0,variables:["a":3]),true)
        XCTAssertNil(interval.contains(x:1,y:0))
        XCTAssertTrue(interval.isInequality)
        XCTAssertEqual(try GraphRelation("x ≠ 0").contains(x:0,y:2),false)
        XCTAssertEqual(try GraphRelation("y ≥ sin(x)").contains(x:0,y:1),true)
        XCTAssertNil(try GraphRelation("y < sqrt(x)").contains(x:-1,y:0))
    }
    func testMalformedRelationsAreRejected() {
        for text in ["", "x<", "=y", "x><y", "(x=y", "x=y)", "sin(x<y)"] { XCTAssertThrowsError(try GraphRelation(text),text) }
    }

    func testAxisSubstitutionAndSingleVariableEquations() throws {
        let circle=try GraphRelation("x^2+y^2=9")
        let residual=circle.boundaries[0]
        let xAxis=residual.substituting(["y":0])
        let yAxis=residual.substituting(["x":0]).replacingVariable("y",with:"x")
        XCTAssertEqual(GraphAnalysis.analyze(xAxis,xRange:-5...5).roots,[-3,3])
        XCTAssertEqual(GraphAnalysis.analyze(yAxis,xRange:-5...5).roots,[-3,3])
        let linear=try GraphRelation("2x+3=7")
        XCTAssertEqual(GraphAnalysis.analyze(linear.boundaries[0],xRange:-5...5).roots,[2])
        let parameter=try GraphExpression("a*x+y").substituting(["a":2,"y":3])
        XCTAssertEqual(parameter.variables,Set(["x"]))
        XCTAssertEqual(parameter.evaluate(x:4),11)
    }
}
