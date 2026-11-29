import XCTest
@testable import MacCalculator

final class GraphExpressionTests: XCTestCase {
    func testArithmeticConstantsAndImplicitMultiplication() throws {
        XCTAssertEqual(try GraphExpression("2x + 2(x + 1)").evaluate(x: 3), 14)
        XCTAssertEqual(try GraphExpression("pi + e").evaluate(x: 0)!, .pi + M_E, accuracy: 1e-12)
    }

    func testExponentPrecedenceAndAssociativity() throws {
        XCTAssertEqual(try GraphExpression("-2^2").evaluate(x: 0), -4)
        XCTAssertEqual(try GraphExpression("2^3^2").evaluate(x: 0), 512)
        XCTAssertEqual(try GraphExpression("2^-2").evaluate(x: 0), 0.25)
        XCTAssertEqual(try GraphExpression("2e").evaluate(x: 0)!, 2 * M_E, accuracy: 1e-12)
    }

    func testFunctionsAndDomains() throws {
        XCTAssertEqual(try GraphExpression("sin(90)").evaluate(x: 0, angleUnit: .degrees)!, 1, accuracy: 1e-12)
        XCTAssertNil(try GraphExpression("sqrt(x)").evaluate(x: -1))
        XCTAssertNil(try GraphExpression("1/x").evaluate(x: 0))
    }

    func testMalformedAndBoundedExpressionsFail() {
        XCTAssertThrowsError(try GraphExpression("sin((x)"))
        XCTAssertThrowsError(try GraphExpression(String(repeating: "1", count: 513)))
        XCTAssertThrowsError(try GraphExpression("sin x"))
        XCTAssertEqual(try GraphExpression("π − 3 ÷ 2").evaluate(x: 0)!, .pi - 1.5, accuracy: 1e-12)
    }

    func testParametersCoordinatesAndBoundedVariableEvaluation() throws {
        let expression = try GraphExpression("a*x + b*y + 2xy")
        XCTAssertEqual(expression.variables, Set(["a","b","x","y"]))
        XCTAssertNil(expression.evaluate(x: 1,y:2))
        XCTAssertEqual(expression.evaluate(x: 1,y: 2,variables:["a":3,"b":4]),15)
        XCTAssertNil(expression.evaluate(x: 0,y: 0,variables:["a":.infinity,"b":1]))
    }
    func testExtendedFunctionsAndArityValidation() throws {
        XCTAssertEqual(try GraphExpression("root(-8,3) + cbrt(27) + log(8,2)").evaluate(x:0)!,4,accuracy:1e-10)
        XCTAssertEqual(try GraphExpression("max(1,2,3)+min(4,5)+5!+10%3").evaluate(x:0),128)
        XCTAssertEqual(try GraphExpression("log10(100)+log2(8)").evaluate(x:0),5)
        XCTAssertEqual(try GraphExpression("asinh(sinh(2))").evaluate(x:0)!,2,accuracy:1e-10)
        XCTAssertNil(try GraphExpression("tan(90)").evaluate(x:0,angleUnit:.degrees))
        XCTAssertNil(try GraphExpression("(-1)!").evaluate(x:0))
        XCTAssertNil(try GraphExpression("171!").evaluate(x:0))
        XCTAssertNil(try GraphExpression("root(-4,2)").evaluate(x:0))
        for text in ["min(1)","sin(1,2)","root(4)","log(8,1,2)","sqrt()"] { XCTAssertThrowsError(try GraphExpression(text),text) }
    }
    func testPolynomialExtractionAndKnownTrigPeriod() throws {
        XCTAssertEqual(try GraphExpression("(x-2)^2+a*x").polynomialCoefficients(variables:["a":3]),[4,-1,1])
        XCTAssertNil(try GraphExpression("sin(x)").polynomialCoefficients())
        XCTAssertNil(try GraphExpression("x+y").polynomialCoefficients())
        XCTAssertEqual(try GraphExpression("cos(60)*x").polynomialCoefficients(angleUnit:.degrees)![1],0.5,accuracy:1e-12)
        XCTAssertEqual(try GraphExpression("sin(2x+1)").knownPeriod()!,Double.pi,accuracy:1e-12)
        XCTAssertEqual(try GraphExpression("tan(x)").knownPeriod(angleUnit:.degrees),180)
        XCTAssertEqual(try GraphExpression("sin(x)^2").knownPeriod()!,Double.pi,accuracy:1e-12)
        XCTAssertThrowsError(try GraphExpression(String(repeating:"-",count:100)+"x"))
    }
}
