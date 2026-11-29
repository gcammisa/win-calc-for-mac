import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct GraphingView: View {
    @StateObject private var workspace = GraphWorkspace()
    @State private var draft = ""
    @State private var draftError: String?
    @State private var selectedID: UUID?
    @State private var inspector: GraphInspector?
    @State private var canvasSize = CGSize(width:440,height:300)
    @State private var layers: [GraphLayer] = []
    @State private var trace: GraphPoint?
    @State private var fileError: String?
    @FocusState private var draftFocused: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: 6) {
            toolbar
            GraphPlotCanvas(workspace:workspace,selectedID:selectedID,size:$canvasSize,layers:$layers,trace:$trace)
                .frame(minHeight:160,maxHeight:.infinity)
                .contextMenu {
                    Button(ui("Copy graph")) { export(copy:true) }
                    Button(ui("Save graph as PNG…")) { export(copy:false) }
                    if let trace { Button(ui("Copy coordinates")) { copyCoordinates(trace) } }
                    Button(ui("Reset view")) { workspace.reset() }
                }
            if workspace.plots.isEmpty {
                Text(ui("Enter an equation or inequality below")).font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)
            } else {
                ScrollView {
                    LazyVStack(spacing:2) { ForEach(workspace.plots) { plot in equationRow(plot) } }
                }.frame(height:CGFloat(min(workspace.plots.count,3))*42)
            }
            HStack(spacing:4) {
                TextField(ui("Equation, e.g. y = a*x² or x²+y² ≤ 9"),text:$draft)
                    .textFieldStyle(.roundedBorder).focused($draftFocused).onSubmit(addEquation)
                    .accessibilityLabel(ui("New equation"))
                Button(action:addEquation) { Image(systemName:"plus").frame(width:36,height:32) }
                    .buttonStyle(ControlButtonStyle()).help(ui("Add equation"))
                    .disabled(draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || workspace.plots.count>=GraphWorkspace.maximumPlots)
            }
            HStack {
                Text(draftError.map(ui) ?? "\(workspace.plots.count)/14 · "+ui("Equations, inequalities and sliders"))
                    .font(.system(size:10)).foregroundStyle(draftError == nil ? Color.secondary : .red).lineLimit(1)
                Spacer(minLength:0)
                if !workspace.parameterNames.isEmpty { Button(ui("Parameters")) { inspector = .parameters }.buttonStyle(.borderless).font(.system(size:11)) }
            }
        }.padding(8)
        .focusedSceneValue(\.graphUndo,GraphUndoActions(undo:workspace.undo,redo:workspace.redo))
        .popover(item:$inspector) { selected in
            GraphInspectorView(kind:selected,workspace:workspace,selectedID:$selectedID,size:canvasSize)
                .frame(width:360,height:440)
        }
        .alert(ui("Unable to save"),isPresented:Binding(get:{fileError != nil},set:{if !$0 {fileError=nil}})) { Button("OK") { fileError=nil } } message: { Text(fileError ?? "") }
    }
    private var toolbar: some View {
        HStack(spacing:2) {
            Menu {
                Picker(ui("Angle"),selection:Binding(get:{workspace.state.angle},set:workspace.setAngle)) {
                    Text(ui("Radians")).tag(GraphExpression.AngleUnit.radians)
                    Text(ui("Degrees")).tag(GraphExpression.AngleUnit.degrees)
                }
                Divider()
                Button(ui("Undo graph change")) { workspace.undo() }.disabled(!workspace.canUndo)
                Button(ui("Redo graph change")) { workspace.redo() }.disabled(!workspace.canRedo)
                Divider()
                Button(ui("Copy graph")) { export(copy:true) }.disabled(layers.isEmpty)
                Button(ui("Save graph as PNG…")) { export(copy:false) }.disabled(layers.isEmpty)
            } label: { Text(workspace.state.angle == .radians ? "RAD" : "DEG").font(.system(size:12,weight:.semibold)).frame(width:44,height:34).contentShape(Rectangle()) }
            .menuStyle(.borderlessButton).fixedSize()
            tool("minus.magnifyingglass","Zoom out") { workspace.zoom(1/1.25) }
            tool("plus.magnifyingglass","Zoom in") { workspace.zoom(1.25) }
            tool("arrow.counterclockwise","Reset view") { workspace.reset() }
            Spacer(minLength:0)
            tool("slider.horizontal.3","Parameters") { inspector = .parameters }
                .disabled(workspace.parameterNames.isEmpty)
            tool("function","Analysis") { inspector = .analysis }.disabled(workspace.plots.isEmpty)
            tool("tablecells","Value table") { inspector = .table }.disabled(workspace.plots.isEmpty)
            tool("gearshape","Graph settings") { inspector = .settings }
        }.frame(height:36)
    }
    private func tool(_ symbol:String,_ title:String,action:@escaping()->Void)->some View {
        Button(action:action) { Image(systemName:symbol).frame(width:32,height:34) }.buttonStyle(ControlButtonStyle()).help(ui(title)).accessibilityLabel(ui(title))
    }
    private func equationRow(_ plot:GraphPlot)->some View {
        HStack(spacing:3) {
            Menu {
                Picker(ui("Color"),selection:Binding(get:{plot.color},set:{workspace.setColor(plot.id,$0)})) {
                    ForEach(GraphWorkspace.colors.indices,id:\.self) { index in Text(ui(GraphWorkspace.colorNames[index])).tag(index) }
                }
                Picker(ui("Line style"),selection:Binding(get:{plot.lineStyle},set:{workspace.setStyle(plot.id,$0)})) {
                    ForEach(GraphLineStyle.allCases,id:\.self) { Text(ui($0.rawValue.capitalized)).tag($0) }
                }
                Button(ui("Analyze equation")) { selectedID=plot.id;inspector = .analysis }
            } label: { Circle().fill(GraphWorkspace.colors[plot.color]).frame(width:12,height:12).frame(width:28,height:32).contentShape(Rectangle()) }
                .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().help(ui("Equation style"))
            TextField(ui("Equation"),text:Binding(get:{plot.text},set:{workspace.edit(plot.id,text:$0); selectedID=plot.id}))
                .textFieldStyle(.plain).font(.system(size:14,design:.monospaced))
                .onSubmit { draftFocused=true }.onTapGesture { selectedID=plot.id }
                .accessibilityLabel(ui("Equation")+" \((workspace.plots.firstIndex(where:{$0.id==plot.id}) ?? 0)+1)")
            if let error=workspace.errors[plot.id] { Image(systemName:"exclamationmark.circle.fill").foregroundStyle(.red).help(ui(error)).accessibilityLabel(ui(error)) }
            Button { workspace.setVisible(plot.id,!plot.visible) } label: { Image(systemName:plot.visible ? "eye" : "eye.slash").frame(width:30,height:32) }
                .buttonStyle(ControlButtonStyle()).help(ui(plot.visible ? "Hide equation" : "Show equation")).accessibilityLabel(ui(plot.visible ? "Hide equation" : "Show equation"))
            Button { workspace.remove(plot.id); if selectedID==plot.id {selectedID=workspace.plots.first?.id} } label: { Image(systemName:"xmark").frame(width:30,height:32) }
                .buttonStyle(ControlButtonStyle()).help(ui("Remove equation")).accessibilityLabel(ui("Remove equation"))
        }.padding(.horizontal,4).frame(height:40)
            .background(Color.primary.opacity(selectedID==plot.id ? 0.075 : 0.035),in:RoundedRectangle(cornerRadius:5))
    }
    private func addEquation() {
        let source=draft.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !source.isEmpty else {return}
        do { selectedID=try workspace.add(source); draft="";draftError=nil;draftFocused=true }
        catch { draftError=error.localizedDescription }
    }
    private func copyCoordinates(_ point:GraphPoint) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString("x = \(GraphNumber.format(point.x)), y = \(GraphNumber.format(point.y))",forType:.string) }
    private func export(copy:Bool) {
        let snapshot=GraphSnapshot(layers:layers,viewport:workspace.viewport,preferences:workspace.state.preferences,trace:nil)
            .frame(width:canvasSize.width,height:canvasSize.height).environment(\.colorScheme,scheme)
        let renderer=ImageRenderer(content:snapshot);renderer.scale=2
        guard let image=renderer.nsImage else {return}
        if copy { NSPasteboard.general.clearContents();NSPasteboard.general.writeObjects([image]);return }
        let panel=NSSavePanel(); panel.allowedContentTypes=[.png];panel.nameFieldStringValue="Calculator Graph.png"
        guard panel.runModal() == .OK,let url=panel.url,let tiff=image.tiffRepresentation,let bitmap=NSBitmapImageRep(data:tiff),let data=bitmap.representation(using:.png,properties:[:]) else {return}
        do { try data.write(to:url) } catch {fileError=error.localizedDescription}
    }
}

enum GraphNumber {
    static func format(_ value:Double)->String {
        guard value.isFinite else {return "—"}
        return value.formatted(.number.precision(.significantDigits(1...9)))
    }
    static func parse(_ text:String)->Double? { guard let normalized=NumericText.normalized(text),let value=Double(normalized),value.isFinite else {return nil};return value }
}

private struct GraphPlotCanvas:View {
    @ObservedObject var workspace:GraphWorkspace
    let selectedID:UUID?
    @Binding var size:CGSize
    @Binding var layers:[GraphLayer]
    @Binding var trace:GraphPoint?
    @State private var dragOrigin:GraphViewport?
    @State private var zoomOrigin:GraphViewport?
    var body:some View {
        GeometryReader { geometry in
            GraphSnapshot(layers:layers,viewport:workspace.viewport,preferences:workspace.state.preferences,trace:trace)
                .contentShape(Rectangle())
                .overlay(alignment:.topTrailing) {
                    if let trace { Text("x: \(GraphNumber.format(trace.x))   y: \(GraphNumber.format(trace.y))").font(.system(size:11,design:.monospaced)).padding(6).background(.regularMaterial,in:RoundedRectangle(cornerRadius:4)).padding(6).allowsHitTesting(false) }
                }
                .overlay { if workspace.plots.isEmpty { Text(ui("Try y = x², x² + y² = 9, or y ≤ a*x")).font(.caption).foregroundStyle(.secondary).padding().allowsHitTesting(false) } }
                .gesture(DragGesture().onChanged { value in
                    if dragOrigin==nil {dragOrigin=workspace.viewport;workspace.checkpoint()}
                    guard var viewport=dragOrigin else {return}
                    viewport.centerX=min(1e12,max(-1e12,viewport.centerX-value.translation.width/viewport.scaleX))
                    viewport.centerY=min(1e12,max(-1e12,viewport.centerY+value.translation.height/viewport.scaleY))
                    workspace.setViewport(viewport)
                }.onEnded {_ in dragOrigin=nil})
                .simultaneousGesture(MagnificationGesture().onChanged { factor in
                    if zoomOrigin==nil {zoomOrigin=workspace.viewport;workspace.checkpoint()}
                    guard var viewport=zoomOrigin else {return};viewport.zoom(factor);workspace.setViewport(viewport)
                }.onEnded {_ in zoomOrigin=nil})
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let location): trace=tracePoint(location,size:geometry.size)
                    case .ended:trace=nil
                    }
                }
                .onAppear {size=geometry.size}.onChange(of:geometry.size) {_,value in size=value}
                .task(id:"\(workspace.revision):\(geometry.size.width):\(geometry.size.height)") {
                    let plots=workspace.plots,relations=workspace.compiled,viewport=workspace.viewport,parameters=workspace.parameters,angle=workspace.state.angle,markers=workspace.state.preferences.markers
                    let width=Double(geometry.size.width),height=Double(geometry.size.height)
                    let task=Task.detached(priority:.userInitiated) { GraphRenderer.render(plots:plots,relations:relations,viewport:viewport,width:width,height:height,parameters:parameters,angle:angle,markers:markers) }
                    let result=await withTaskCancellationHandler(operation:{await task.value},onCancel:{task.cancel()})
                    if !Task.isCancelled {layers=result}
                }
                .accessibilityElement(children:.ignore).accessibilityLabel(ui("Graph"))
                .accessibilityValue(workspace.plots.filter(\.visible).map(\.text).joined(separator:"; "))
        }
    }
    private func tracePoint(_ pointer:CGPoint,size:CGSize)->GraphPoint {
        var best=pointer,bestDistance=24.0*24.0
        let candidates=layers.filter {selectedID == nil || $0.id==selectedID}
        for layer in candidates {
            for segment in layer.segments where segment.count>1 {
                for index in 1..<segment.count {
                    let a=segment[index-1],b=segment[index],dx=b.x-a.x,dy=b.y-a.y,length=dx*dx+dy*dy
                    guard length>0 else {continue}
                    let t=min(1,max(0,((pointer.x-a.x)*dx+(pointer.y-a.y)*dy)/length))
                    let x=a.x+t*dx,y=a.y+t*dy,distance=pow(pointer.x-x,2)+pow(pointer.y-y,2)
                    if distance<bestDistance {bestDistance=distance;best=CGPoint(x:x,y:y)}
                }
            }
        }
        return GraphPoint(x:workspace.viewport.x(best.x,width:size.width),y:workspace.viewport.y(best.y,height:size.height))
    }
}

struct GraphSnapshot:View {
    let layers:[GraphLayer]
    let viewport:GraphViewport
    let preferences:GraphPreferences
    let trace:GraphPoint?
    @Environment(\.colorScheme) private var scheme
    var body:some View {
        Canvas {context,size in
            let ink=scheme == .dark ? Color.white : Color.black
            for layer in layers {
                let color=GraphWorkspace.colors[layer.color]
                if !layer.fill.isEmpty {
                    var fill=Path();for cell in layer.fill {fill.addRect(CGRect(x:cell.x,y:cell.y,width:cell.width,height:cell.height))}
                    context.fill(fill,with:.color(color.opacity(0.13)))
                }
            }
            if preferences.grid || preferences.axes {drawGrid(context:&context,size:size,ink:ink)}
            for layer in layers {
                var path=Path()
                for segment in layer.segments {
                    guard let first=segment.first else {continue};path.move(to:CGPoint(x:first.x,y:first.y))
                    for point in segment.dropFirst() {path.addLine(to:CGPoint(x:point.x,y:point.y))}
                }
                let dash:[CGFloat]=layer.style == .dashed ? [7,4] : layer.style == .dotted ? [1,4] : []
                context.stroke(path,with:.color(GraphWorkspace.colors[layer.color]),style:StrokeStyle(lineWidth:2,lineCap:.round,dash:dash))
                if preferences.markers {
                    for point in layer.features where point.x>=0 && point.x<=size.width && point.y>=0 && point.y<=size.height {
                        let marker=Path(ellipseIn:CGRect(x:point.x-4,y:point.y-4,width:8,height:8))
                        context.fill(marker,with:.color(GraphWorkspace.colors[layer.color]));context.stroke(marker,with:.color(ink),lineWidth:1)
                    }
                }
            }
            if let trace {
                let x=viewport.pixelX(trace.x,width:size.width),y=viewport.pixelY(trace.y,height:size.height)
                var cross=Path();cross.move(to:CGPoint(x:x,y:0));cross.addLine(to:CGPoint(x:x,y:size.height));cross.move(to:CGPoint(x:0,y:y));cross.addLine(to:CGPoint(x:size.width,y:y))
                context.stroke(cross,with:.color(ink.opacity(0.4)),style:StrokeStyle(lineWidth:0.5,dash:[3,3]))
                context.fill(Path(ellipseIn:CGRect(x:x-4,y:y-4,width:8,height:8)),with:.color(.accentColor))
            }
        }.background(scheme == .dark ? Color(white:0.12) : .white).clipShape(RoundedRectangle(cornerRadius:6))
    }
    private func drawGrid(context:inout GraphicsContext,size:CGSize,ink:Color) {
        let x0=viewport.pixelX(0,width:size.width),y0=viewport.pixelY(0,height:size.height)
        if preferences.grid {
            var grid=Path()
            let xs=ticks(center:viewport.centerX,scale:viewport.scaleX,length:size.width)
            for value in xs {
                let x=viewport.pixelX(value,width:size.width);grid.move(to:CGPoint(x:x,y:0));grid.addLine(to:CGPoint(x:x,y:size.height))
                if preferences.axes {context.draw(Text(GraphNumber.format(value)).font(.system(size:9)).foregroundColor(ink.opacity(0.65)),at:CGPoint(x:min(size.width-24,max(4,x+3)),y:min(size.height-14,max(4,y0+3))),anchor:.topLeading)}
            }
            for value in ticks(center:viewport.centerY,scale:viewport.scaleY,length:size.height) {
                let y=viewport.pixelY(value,height:size.height);grid.move(to:CGPoint(x:0,y:y));grid.addLine(to:CGPoint(x:size.width,y:y))
                if preferences.axes && abs(value)>1e-12 {context.draw(Text(GraphNumber.format(value)).font(.system(size:9)).foregroundColor(ink.opacity(0.65)),at:CGPoint(x:min(size.width-32,max(4,x0+4)),y:min(size.height-14,max(4,y+2))),anchor:.topLeading)}
            }
            context.stroke(grid,with:.color(ink.opacity(0.12)),lineWidth:0.5)
        }
        if preferences.axes {
            var axes=Path();axes.move(to:CGPoint(x:x0,y:0));axes.addLine(to:CGPoint(x:x0,y:size.height));axes.move(to:CGPoint(x:0,y:y0));axes.addLine(to:CGPoint(x:size.width,y:y0))
            context.stroke(axes,with:.color(ink.opacity(0.4)),lineWidth:1)
        }
    }
    private func ticks(center:Double,scale:Double,length:Double)->[Double] {
        let target=64/scale,power=pow(10,floor(log10(target))),normalized=target/power
        let step=(normalized<1.5 ? 1.0 : normalized<3.5 ? 2.0 : normalized<7.5 ? 5.0 : 10.0)*power
        let first=ceil((center-length/scale/2)/step),last=floor((center+length/scale/2)/step)
        guard first.isFinite,last.isFinite,last>=first,last-first<500 else {return []}
        return stride(from:first,through:last,by:1).map {$0*step}
    }
}
