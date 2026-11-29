import SwiftUI
import AppKit

struct GraphPlot: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var text: String
    var color: Int
    var visible = true
    var lineStyle = GraphLineStyle.solid
}
enum GraphLineStyle: String, Codable, CaseIterable, Sendable { case solid, dashed, dotted }
struct GraphViewport: Codable, Equatable, Sendable {
    var centerX = 0.0, centerY = 0.0
    var scaleX = 48.0, scaleY = 48.0
    func x(_ pixel: Double, width: Double) -> Double { centerX + (pixel - width / 2) / scaleX }
    func y(_ pixel: Double, height: Double) -> Double { centerY - (pixel - height / 2) / scaleY }
    func pixelX(_ x: Double, width: Double) -> Double { width / 2 + (x - centerX) * scaleX }
    func pixelY(_ y: Double, height: Double) -> Double { height / 2 - (y - centerY) * scaleY }
    mutating func zoom(_ factor: Double) {
        scaleX = min(100_000, max(0.0001, scaleX * factor))
        scaleY = min(100_000, max(0.0001, scaleY * factor))
    }
    var isValid: Bool { [centerX,centerY,scaleX,scaleY].allSatisfy(\.isFinite) && abs(centerX) <= 1e12 && abs(centerY) <= 1e12 && (0.0001...100_000).contains(scaleX) && (0.0001...100_000).contains(scaleY) }
}
struct GraphPreferences: Codable, Equatable, Sendable {
    var grid = true, axes = true, proportional = true, markers = false
}
struct GraphSession: Codable {
    var plots: [GraphPlot] = []
    var parameters: [String:Double] = [:]
    var viewport = GraphViewport()
    var preferences = GraphPreferences()
    var angle = GraphExpression.AngleUnit.radians
}

@MainActor final class GraphWorkspace: ObservableObject {
    static let maximumPlots = 14
    static let colors: [Color] = [.blue,.orange,.green,.purple,.red,.cyan,.pink,.indigo,.brown,.mint,.yellow,.teal,Color(red:0.6,green:0.3,blue:0.7),Color(red:0.4,green:0.6,blue:0.2)]
    static let colorNames = ["Blue","Orange","Green","Purple","Red","Cyan","Pink","Indigo","Brown","Mint","Yellow","Teal","Violet","Olive"]
    @Published private(set) var state = GraphSession()
    @Published private(set) var revision = 0
    @Published private(set) var errors: [UUID:String] = [:]
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false
    private(set) var compiled: [UUID:GraphRelation] = [:]
    private let defaults: UserDefaults
    private var undoStates: [GraphSession] = [], redoStates: [GraphSession] = []
    var plots: [GraphPlot] { state.plots }
    var viewport: GraphViewport { state.viewport }
    var parameters: [String:Double] { state.parameters }
    var parameterNames: [String] { Set(compiled.values.flatMap { $0.variables }).sorted() }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: "graph-workspace"), data.count <= 100_000,
           let saved = try? JSONDecoder().decode(GraphSession.self, from: data), saved.plots.count <= Self.maximumPlots,
           saved.viewport.isValid, saved.parameters.values.allSatisfy({ $0.isFinite && abs($0) <= 1e12 }),
           saved.plots.allSatisfy({ $0.text.count <= 512 && (0..<Self.colors.count).contains($0.color) }),
           Set(saved.plots.map(\.id)).count == saved.plots.count {
            state = saved
        }
        rebuild()
    }
    private func rebuild() {
        var relations: [UUID:GraphRelation] = [:], messages: [UUID:String] = [:]
        for plot in state.plots {
            do { relations[plot.id] = try GraphRelation(plot.text) }
            catch { messages[plot.id] = error.localizedDescription }
        }
        compiled = relations; errors = messages
        for name in parameterNames where state.parameters[name] == nil { state.parameters[name] = 1 }
        publish()
    }
    private func publish() {
        revision += 1
        if let data=try? JSONEncoder().encode(state) {defaults.set(data,forKey:"graph-workspace")}
    }
    func checkpoint() {
        undoStates.append(state); undoStates = Array(undoStates.suffix(50)); redoStates = []
        canUndo = true; canRedo = false
    }
    func undo() {
        guard let previous = undoStates.popLast() else { return }
        redoStates.append(state); state = previous; rebuild()
        canUndo = !undoStates.isEmpty; canRedo = true
    }
    func redo() {
        guard let next = redoStates.popLast() else { return }
        undoStates.append(state); state = next; rebuild()
        canUndo = true; canRedo = !redoStates.isEmpty
    }
    @discardableResult func add(_ text: String) throws -> UUID {
        guard state.plots.count < Self.maximumPlots else { throw GraphExpression.ExpressionError.invalid("A maximum of 14 equations is supported") }
        _ = try GraphRelation(text)
        checkpoint(); let plot = GraphPlot(text: text, color: state.plots.count % Self.colors.count)
        state.plots.append(plot); rebuild(); return plot.id
    }
    func edit(_ id: UUID, text: String) {
        guard text.count <= 512, let index = state.plots.firstIndex(where: { $0.id == id }) else { return }
        checkpoint(); state.plots[index].text = text; rebuild()
    }
    func remove(_ id: UUID) { checkpoint(); state.plots.removeAll { $0.id == id }; rebuild() }
    func setVisible(_ id: UUID, _ value: Bool) { mutate(id) { $0.visible = value } }
    func setColor(_ id: UUID, _ value: Int) { guard Self.colors.indices.contains(value) else { return }; mutate(id) { $0.color = value } }
    func setStyle(_ id: UUID, _ value: GraphLineStyle) { mutate(id) { $0.lineStyle = value } }
    private func mutate(_ id: UUID, _ change: (inout GraphPlot) -> Void) {
        guard let index = state.plots.firstIndex(where: { $0.id == id }) else { return }
        checkpoint(); change(&state.plots[index]); rebuild()
    }
    func setParameter(_ name: String, _ value: Double) { guard value.isFinite, abs(value) <= 1e12 else { return }; state.parameters[name] = value; publish() }
    func setViewport(_ viewport: GraphViewport) { guard viewport.isValid else { return }; state.viewport = viewport; publish() }
    func zoom(_ factor: Double) { checkpoint(); var viewport = state.viewport; viewport.zoom(factor); setViewport(viewport) }
    func reset() { checkpoint(); setViewport(GraphViewport()) }
    func setAngle(_ value: GraphExpression.AngleUnit) { checkpoint(); state.angle = value; publish() }
    func setPreference(_ key: WritableKeyPath<GraphPreferences,Bool>, _ value: Bool) { checkpoint(); state.preferences[keyPath:key] = value; publish() }
    func fit(xMin: Double, xMax: Double, yMin: Double, yMax: Double, size: CGSize) -> Bool {
        guard [xMin,xMax,yMin,yMax].allSatisfy({ $0.isFinite && abs($0) <= 1e12 }), xMin < xMax, yMin < yMax, size.width > 0, size.height > 0 else { return false }
        var viewport = GraphViewport(centerX: (xMin+xMax)/2, centerY: (yMin+yMax)/2, scaleX: size.width/(xMax-xMin), scaleY: size.height/(yMax-yMin))
        if state.preferences.proportional { let scale = min(viewport.scaleX,viewport.scaleY); viewport.scaleX = scale; viewport.scaleY = scale }
        guard viewport.isValid else { return false }
        checkpoint(); setViewport(viewport); return true
    }
}
