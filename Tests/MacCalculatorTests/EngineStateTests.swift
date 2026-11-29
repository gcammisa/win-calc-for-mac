import XCTest
import EngineBridge
@testable import MacCalculator

final class EngineStateTests:XCTestCase {
    private func commands(_ pointer:UnsafePointer<CChar>?)->[Int32] {String(cString:pointer!).split(separator:",").compactMap {Int32($0)}}
    private func send(_ engine:UnsafeMutableRawPointer,_ codes:[Int32]) {codes.forEach {calc_send(engine,$0)}}
    private func replay(_ engine:UnsafeMutableRawPointer,_ codes:[Int32],mode:Int32=0,angle:Int32=321)->Int32 {codes.withUnsafeBufferPointer {calc_replay(engine,$0.baseAddress,UInt32($0.count),mode,angle)}}
    func testHistoryRestoresExpressionAndRepeatedEquals() {
        let engine=calc_create()!;defer {calc_destroy(engine)}
        send(engine,[132,93,133,121])
        var codes=commands(calc_history_commands(engine,0));if codes.last != 121 {codes.append(121)}
        send(engine,[81,139])
        XCTAssertEqual(replay(engine,codes),1)
        XCTAssertEqual(String(cString:calc_display(engine)),"5")
        XCTAssertTrue(String(cString:calc_expression(engine)).contains("+"))
        calc_send(engine,121)
        XCTAssertEqual(String(cString:calc_display(engine)),"8")
    }
    func testReplayPreservesPendingExpressionAndRejectsCommandsAtomically() {
        let engine=calc_create()!;defer {calc_destroy(engine)}
        XCTAssertEqual(replay(engine,[132,93]),1)
        send(engine,[133,121]);XCTAssertEqual(String(cString:calc_display(engine)),"5")
        XCTAssertEqual(replay(engine,[132,9999]),0)
        XCTAssertEqual(String(cString:calc_display(engine)),"5")
    }
    func testExactMemorySurvivesRoundTripWithoutDecimalRounding() {
        let engine=calc_create()!;defer {calc_destroy(engine)}
        send(engine,[131,91,133,121]);calc_memory_action(engine,0,0)
        let saved=String(cString:calc_memory_export(engine))
        calc_memory_action(engine,5,0)
        XCTAssertEqual(saved.withCString {calc_memory_import(engine,$0)},1)
        send(engine,[81]);calc_memory_action(engine,1,0);send(engine,[92,133,121])
        XCTAssertEqual(String(cString:calc_display(engine)),"1")
        XCTAssertEqual("MC1 1 1 0 1 1 1 0 1 0".withCString {calc_memory_import(engine,$0)},0)
        XCTAssertEqual(calc_memory_count(engine),1)
    }
    @MainActor func testUndoRedoAndRelaunchPreserveActualMathState() async {
        let name="StateTests.\(UUID())",defaults=UserDefaults(suiteName:name)!
        defer {defaults.removePersistentDomain(forName:name)}
        let model=CalculatorModel(defaults:defaults)
        model.send(132);model.send(93);model.send(133);model.send(121)
        XCTAssertEqual(model.display,"5")
        model.undo();XCTAssertEqual(model.display,"3")
        model.redo();XCTAssertEqual(model.display,"5")
        let restored=CalculatorModel(defaults:defaults)
        XCTAssertEqual(restored.display,"5")
        restored.send(121);XCTAssertEqual(restored.display,"8")
    }
    @MainActor func testDigitRecoversFromErrorAndHistoryTapRestoresExpression() async {
        let name="StateTests.\(UUID())",defaults=UserDefaults(suiteName:name)!
        defer {defaults.removePersistentDomain(forName:name)}
        let model=CalculatorModel(defaults:defaults)
        model.send(131);model.send(91);model.send(130);model.send(121)
        XCTAssertTrue(model.isError)
        model.send(137);XCTAssertEqual(model.display,"7");XCTAssertFalse(model.isError)
        model.send(93);model.send(132);model.send(121)
        let entry=model.history.first!
        model.send(81);model.restoreHistory(entry)
        XCTAssertEqual(model.display,"9");XCTAssertTrue(model.expression.contains("+"))
        model.send(121);XCTAssertEqual(model.display,"11")
    }
    @MainActor func testSameCalculatorResumesAfterVisitingConverter() async {
        let name="StateTests.\(UUID())",defaults=UserDefaults(suiteName:name)!
        defer {defaults.removePersistentDomain(forName:name)}
        let model=CalculatorModel(defaults:defaults)
        model.send(132);model.send(93)
        model.navigate(.date);model.select(.standard);model.send(133);model.send(121)
        XCTAssertEqual(model.display,"5")
    }
}
