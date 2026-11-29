import XCTest
@testable import MacCalculator

final class GraphWorkspaceTests:XCTestCase {
    @MainActor func testFourteenCurvesVisibilityUndoAndPersistence() async throws {
        let name="GraphWorkspaceTests.\(UUID())",defaults=UserDefaults(suiteName:name)!
        defer {defaults.removePersistentDomain(forName:name)}
        let workspace=GraphWorkspace(defaults:defaults)
        XCTAssertTrue(workspace.plots.isEmpty)
        for index in 0..<14 {_=try workspace.add("y=x+\(index)")}
        XCTAssertThrowsError(try workspace.add("y=x+14"))
        let first=workspace.plots[0].id
        workspace.setVisible(first,false)
        XCTAssertFalse(workspace.plots[0].visible)
        workspace.undo();XCTAssertTrue(workspace.plots[0].visible)
        workspace.redo();XCTAssertFalse(workspace.plots[0].visible)
        let restored=GraphWorkspace(defaults:defaults)
        XCTAssertEqual(restored.plots.count,14)
        XCTAssertFalse(restored.plots[0].visible)
    }
    @MainActor func testParameterAndViewportValidation() async throws {
        let name="GraphWorkspaceTests.\(UUID())",defaults=UserDefaults(suiteName:name)!
        defer {defaults.removePersistentDomain(forName:name)}
        let workspace=GraphWorkspace(defaults:defaults)
        _=try workspace.add("y=a*x+b")
        XCTAssertEqual(workspace.parameterNames,["a","b"])
        workspace.setParameter("a",3)
        let relation=workspace.compiled.values.first!
        XCTAssertEqual(relation.explicitY?.evaluate(x:2,variables:workspace.parameters),7)
        XCTAssertFalse(workspace.fit(xMin:2,xMax:1,yMin:0,yMax:1,size:CGSize(width:400,height:300)))
        XCTAssertFalse(workspace.fit(xMin:0,xMax:.infinity,yMin:0,yMax:1,size:CGSize(width:400,height:300)))
        XCTAssertTrue(workspace.fit(xMin:-5,xMax:5,yMin:-5,yMax:5,size:CGSize(width:400,height:300)))
        XCTAssertEqual(workspace.viewport.scaleX,workspace.viewport.scaleY)
    }
    func testImplicitCircleSegmentsLieOnCircle() throws {
        let plot=GraphPlot(text:"x^2+y^2=9",color:0),viewport=GraphViewport()
        let layers=GraphRenderer.render(plots:[plot],relations:[plot.id:try GraphRelation(plot.text)],viewport:viewport,width:400,height:400,parameters:[:],angle:.radians)
        XCTAssertGreaterThan(layers.first!.segments.count,20)
        for segment in layers.first!.segments {
            for point in segment {
                let x=viewport.x(point.x,width:400),y=viewport.y(point.y,height:400)
                XCTAssertEqual(x*x+y*y,9,accuracy:0.003)
            }
        }
    }
    func testInequalityShadesOnlyIncludedCenters() throws {
        let plot=GraphPlot(text:"x^2+y^2<=9",color:0),viewport=GraphViewport()
        let layers=GraphRenderer.render(plots:[plot],relations:[plot.id:try GraphRelation(plot.text)],viewport:viewport,width:400,height:400,parameters:[:],angle:.radians)
        XCTAssertFalse(layers[0].fill.isEmpty)
        for cell in layers[0].fill {
            let x=viewport.x(cell.x+(cell.width-0.2)/2,width:400),y=viewport.y(cell.y+(cell.height-0.2)/2,height:400)
            XCTAssertLessThanOrEqual(x*x+y*y,9.00001)
        }
    }
    func testImplicitPoleIsNotDrawnAsAnEquationSolution() throws {
        let plot=GraphPlot(text:"1/x=0",color:0)
        let layers=GraphRenderer.render(plots:[plot],relations:[plot.id:try GraphRelation(plot.text)],viewport:GraphViewport(),width:400,height:400,parameters:[:],angle:.radians)
        XCTAssertTrue(layers[0].segments.isEmpty)
    }
}
