import SwiftUI
import AppKit
import UniformTypeIdentifiers

enum GraphInspector:String,Identifiable { case parameters,analysis,table,settings;var id:String {rawValue} }

struct GraphInspectorView:View {
    let kind:GraphInspector
    @ObservedObject var workspace:GraphWorkspace
    @Binding var selectedID:UUID?
    let size:CGSize
    @State private var report:GraphAnalysis.Report?
    @State private var xMinimum="-10"
    @State private var xMaximum="10"
    @State private var yMinimum="-10"
    @State private var yMaximum="10"
    @State private var rangeError=false
    @State private var tableStart="-5"
    @State private var tableStep="1"
    @State private var derivativeAt="0"
    @State private var integralFrom="0"
    @State private var integralTo="1"
    @State private var integralValue:Double?
    @State private var integralAttempted=false
    @State private var integralBusy=false
    @State private var error:String?
    @State private var parameterBounds:[String:ClosedRange<Double>]=[:]

    private var selected:GraphPlot? {workspace.plots.first(where:{$0.id==selectedID}) ?? workspace.plots.first}
    private var relation:GraphRelation? {selected.flatMap {workspace.compiled[$0.id]}}
    private var expression:GraphExpression? {
        if let explicit=relation?.explicitY {return explicit}
        if let boundary=relation?.boundaries.first,!boundary.variables.contains("y") {return boundary}
        return nil
    }
    private var xRange:ClosedRange<Double> {
        workspace.viewport.x(0,width:size.width)...workspace.viewport.x(size.width,width:size.width)
    }
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            Text(ui(title)).font(.title3.weight(.semibold)).padding(.horizontal,14).padding(.top,14)
            if kind == .analysis || kind == .table { equationPicker.padding(.horizontal,14) }
            ScrollView {
                VStack(alignment:.leading,spacing:14) {
                    switch kind {
                    case .parameters:parameters
                    case .settings:settings
                    case .analysis:analysis
                    case .table:table
                    }
                }.padding(14)
            }
        }
        .onAppear {
            if selectedID==nil {selectedID=workspace.plots.first?.id}
            xMinimum=GraphNumber.format(xRange.lowerBound);xMaximum=GraphNumber.format(xRange.upperBound)
            yMinimum=GraphNumber.format(workspace.viewport.y(size.height,height:size.height));yMaximum=GraphNumber.format(workspace.viewport.y(0,height:size.height))
        }
        .task(id:"\(selectedID?.uuidString ?? ""):\(workspace.revision)") {
            guard kind == .analysis,let expression else {report=nil;return}
            report=nil
            let range=xRange,parameters=workspace.parameters,angle=workspace.state.angle
            let job=Task.detached(priority:.userInitiated) {GraphAnalysis.analyze(expression,xRange:range,variables:parameters,angleUnit:angle)}
            let value=await withTaskCancellationHandler(operation:{await job.value},onCancel:{job.cancel()})
            if !Task.isCancelled {report=value}
        }
        .alert(ui("Unable to save"),isPresented:Binding(get:{error != nil},set:{if !$0 {error=nil}})) {Button("OK") {error=nil}} message:{Text(error ?? "")}
    }
    private var title:String {switch kind {case .parameters:return "Parameters";case .settings:return "Graph settings";case .analysis:return "Analysis";case .table:return "Value table"}}
    private var equationPicker:some View {
        Picker(ui("Equation"),selection:Binding(get:{selected?.id},set:{selectedID=$0})) {
            ForEach(workspace.plots) {plot in Text(plot.text).lineLimit(1).tag(Optional(plot.id))}
        }.labelsHidden()
    }
    private var parameters:some View {
        VStack(alignment:.leading,spacing:18) {
            if workspace.parameterNames.isEmpty {Text(ui("Use a letter such as a in y = a*x to create a slider")).foregroundStyle(.secondary)}
            ForEach(workspace.parameterNames,id:\.self) {name in
                VStack(alignment:.leading,spacing:8) {
                    HStack {
                        Text(name).font(.system(.headline,design:.monospaced))
                        Spacer()
                        TextField(name,value:Binding(get:{workspace.parameters[name] ?? 1},set:{workspace.setParameter(name,$0)}),format:.number)
                            .textFieldStyle(.roundedBorder).frame(width:100).accessibilityLabel(ui("Parameter")+" "+name)
                    }
                    let bounds=parameterBounds[name] ?? -10...10
                    Slider(value:Binding(get:{min(bounds.upperBound,max(bounds.lowerBound,workspace.parameters[name] ?? 1))},set:{workspace.setParameter(name,$0)}),in:bounds,step:(bounds.upperBound-bounds.lowerBound)/200) {Text(name)} onEditingChanged:{editing in if editing {workspace.checkpoint()}}
                    HStack {
                        TextField(ui("Minimum"),value:Binding(get:{bounds.lowerBound},set:{if $0<bounds.upperBound && $0.isFinite {parameterBounds[name]=$0...bounds.upperBound}}),format:.number)
                        Text("…")
                        TextField(ui("Maximum"),value:Binding(get:{bounds.upperBound},set:{if $0>bounds.lowerBound && $0.isFinite {parameterBounds[name]=bounds.lowerBound...$0}}),format:.number)
                    }.textFieldStyle(.roundedBorder).font(.caption)
                }
            }
        }
    }
    private var settings:some View {
        VStack(alignment:.leading,spacing:12) {
            Toggle(ui("Show grid"),isOn:preference(\.grid))
            Toggle(ui("Show axes"),isOn:preference(\.axes))
            Toggle(ui("Equal scale on both axes"),isOn:preference(\.proportional))
            Toggle(ui("Mark roots and extrema"),isOn:preference(\.markers))
            Divider()
            Text(ui("Visible range")).font(.headline)
            HStack {rangeField("X min",text:$xMinimum);rangeField("X max",text:$xMaximum)}
            HStack {rangeField("Y min",text:$yMinimum);rangeField("Y max",text:$yMaximum)}
            Button(ui("Apply range")) {
                guard let x0=GraphNumber.parse(xMinimum),let x1=GraphNumber.parse(xMaximum),let y0=GraphNumber.parse(yMinimum),let y1=GraphNumber.parse(yMaximum) else {rangeError=true;return}
                rangeError = !workspace.fit(xMin:x0,xMax:x1,yMin:y0,yMax:y1,size:size)
            }.buttonStyle(.borderedProminent)
            if rangeError {Text(ui("Enter finite increasing ranges")).font(.caption).foregroundStyle(.red)}
            Text(ui("With equal scale enabled, the range may expand to keep shapes proportional.")).font(.caption).foregroundStyle(.secondary)
        }
    }
    private func preference(_ key:WritableKeyPath<GraphPreferences,Bool>)->Binding<Bool> {Binding(get:{workspace.state.preferences[keyPath:key]},set:{workspace.setPreference(key,$0)})}
    private func rangeField(_ label:String,text:Binding<String>)->some View {VStack(alignment:.leading,spacing:4) {Text(label).font(.caption);TextField(label,text:text).textFieldStyle(.roundedBorder).onSubmit {}}}
    @ViewBuilder private var analysis:some View {
        if expression==nil {
            Text(ui("Use tracing to inspect this implicit curve or inequality. Function analysis requires y = f(x).")).foregroundStyle(.secondary)
        } else if let report {
            Text(ui("Numerical analysis in the visible X range")+" [\(GraphNumber.format(xRange.lowerBound)), \(GraphNumber.format(xRange.upperBound))]")
                .font(.caption).foregroundStyle(.secondary)
            if relation?.explicitY == nil {Text(ui("Real solutions for x")).font(.headline)}
            resultRow("Roots",value:report.isZeroFunction ? ui("Every point in the visible range") : list(report.roots))
            if relation?.explicitY != nil {
                resultRow("Y intercept",value:report.yIntercept.map(GraphNumber.format) ?? "—")
                if let range=report.sampledRange {resultRow("Sampled Y range",value:interval(range))}
                resultRow("Sampled domain",value:report.domainIntervals.map(interval).joined(separator:" ∪ "))
                if let parity=report.parity {resultRow("Symmetry",value:ui(parity.capitalized))}
                if let period=report.period {resultRow("Period",value:GraphNumber.format(period))}
                ForEach(Array(report.extrema.enumerated()),id:\.offset) {_,feature in resultRow(feature.kind.rawValue.capitalized,value:point(feature.x,feature.y))}
                ForEach(Array(report.inflections.enumerated()),id:\.offset) {_,feature in resultRow("Inflection",value:point(feature.x,feature.y))}
                if !report.verticalAsymptotes.isEmpty {resultRow("Vertical asymptotes",value:list(report.verticalAsymptotes))}
                if !report.horizontalAsymptotes.isEmpty {resultRow("Horizontal asymptotes",value:list(report.horizontalAsymptotes))}
                if let oblique=report.obliqueAsymptote {resultRow("Oblique asymptote",value:"y = \(GraphNumber.format(oblique.slope))x + \(GraphNumber.format(oblique.intercept))")}
                if !report.monotonicity.isEmpty {
                    DisclosureGroup(ui("Monotonicity")) {ForEach(Array(report.monotonicity.enumerated()),id:\.offset) {_,item in resultRow(item.direction.rawValue.capitalized,value:interval(item.range))}}
                }
                Divider()
                HStack {
                    Text("f′(x)");TextField("x",text:$derivativeAt).textFieldStyle(.roundedBorder)
                    Text(derivative.map(GraphNumber.format) ?? "—").textSelection(.enabled)
                }
                HStack {rangeField("∫ from",text:$integralFrom);rangeField("to",text:$integralTo)}
                Button(ui("Calculate integral")) {calculateIntegral()}.disabled(integralBusy)
                if integralBusy {ProgressView().controlSize(.small)}
                if integralAttempted {Text(integralValue.map(GraphNumber.format) ?? ui("Integral is undefined or did not converge")).textSelection(.enabled)}
            }
        } else {ProgressView().frame(maxWidth:.infinity)}
    }
    private var derivative:Double? {guard let expression,let x=GraphNumber.parse(derivativeAt) else {return nil};return GraphAnalysis.derivative(expression,at:x,variables:workspace.parameters,angleUnit:workspace.state.angle)}
    private func calculateIntegral() {
        guard let expression,let from=GraphNumber.parse(integralFrom),let to=GraphNumber.parse(integralTo) else {integralValue=nil;integralAttempted=true;return}
        integralBusy=true
        let variables=workspace.parameters,angle=workspace.state.angle
        Task {
            let value=await Task.detached(priority:.userInitiated) {GraphAnalysis.integral(expression,from:from,to:to,variables:variables,angleUnit:angle)}.value
            integralValue=value;integralAttempted=true;integralBusy=false
        }
    }
    private var tableRows:[(Double,Double?)] {
        guard let expression=relation?.explicitY,let start=GraphNumber.parse(tableStart),let step=GraphNumber.parse(tableStep),step != 0 else {return []}
        return (0..<31).map {index in let x=start+Double(index)*step;return (x,expression.evaluate(x:x,variables:workspace.parameters,angleUnit:workspace.state.angle))}
    }
    private var table:some View {
        VStack(alignment:.leading,spacing:10) {
            if relation?.explicitY==nil {Text(ui("The value table requires y = f(x)")).foregroundStyle(.secondary)}
            else {
                HStack {rangeField("Start X",text:$tableStart);rangeField("Step",text:$tableStep)}
                HStack {Text("x").frame(maxWidth:.infinity);Text("y").frame(maxWidth:.infinity)}.font(.headline)
                ForEach(Array(tableRows.enumerated()),id:\.offset) {_,row in
                    HStack {Text(GraphNumber.format(row.0)).frame(maxWidth:.infinity,alignment:.trailing);Text(row.1.map(GraphNumber.format) ?? "—").frame(maxWidth:.infinity,alignment:.trailing)}
                        .font(.system(size:12,design:.monospaced)).textSelection(.enabled)
                }
                Button(ui("Export CSV…")) {exportTable()}.disabled(tableRows.isEmpty)
            }
        }
    }
    private func exportTable() {
        let panel=NSSavePanel();panel.allowedContentTypes=[.commaSeparatedText];panel.nameFieldStringValue="Graph Values.csv"
        guard panel.runModal() == .OK,let url=panel.url else {return}
        let rows=tableRows.map {"\($0.0),"+($0.1.map { String($0) } ?? "")}
        do {try ("x,y\n"+rows.joined(separator:"\n")).write(to:url,atomically:true,encoding:.utf8)} catch {self.error=error.localizedDescription}
    }
    private func resultRow(_ label:String,value:String)->some View {VStack(alignment:.leading,spacing:3) {Text(ui(label)).font(.caption).foregroundStyle(.secondary);Text(value.isEmpty ? "—" : value).font(.system(size:13,design:.monospaced)).textSelection(.enabled)}}
    private func point(_ x:Double,_ y:Double)->String {"(\(GraphNumber.format(x)), \(GraphNumber.format(y)))"}
    private func interval(_ range:ClosedRange<Double>)->String {"[\(GraphNumber.format(range.lowerBound)), \(GraphNumber.format(range.upperBound))]"}
    private func list(_ values:[Double])->String {values.isEmpty ? "—" : values.map(GraphNumber.format).joined(separator:", ")}
}
