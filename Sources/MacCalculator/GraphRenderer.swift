import Foundation

struct GraphPoint: Sendable { let x: Double; let y: Double }
struct GraphCell: Sendable { let x: Double; let y: Double; let width: Double; let height: Double }
struct GraphLayer: Sendable {
    let id: UUID
    let color: Int
    let style: GraphLineStyle
    var segments: [[GraphPoint]] = []
    var fill: [GraphCell] = []
    var features: [GraphPoint] = []
}
enum GraphRenderer {
    static func render(plots: [GraphPlot], relations: [UUID:GraphRelation], viewport: GraphViewport, width: Double, height: Double, parameters: [String:Double], angle: GraphExpression.AngleUnit, markers: Bool = false) -> [GraphLayer] {
        guard width > 0, height > 0, width <= 20_000, height <= 20_000 else { return [] }
        var layers: [GraphLayer] = []
        for plot in plots where plot.visible {
            if Task.isCancelled { return [] }
            guard let relation = relations[plot.id] else { continue }
            var layer = GraphLayer(id:plot.id,color:plot.color,style:plot.lineStyle)
            if !relation.isInequality, let expression = relation.explicitY {
                layer.segments = explicit(expression, horizontal: true, viewport:viewport, width:width,height:height,parameters:parameters,angle:angle)
            } else if !relation.isInequality, let expression = relation.explicitX {
                layer.segments = explicit(expression, horizontal: false, viewport:viewport, width:width,height:height,parameters:parameters,angle:angle)
            } else {
                // Bound total sampling work independently of display resolution.
                let step = max(7.0, max(width,height)/180)
                let columns = Int(ceil(width/step)), rows = Int(ceil(height/step))
                if relation.isInequality {
                    for row in 0..<rows {
                        if Task.isCancelled { return [] }
                        for column in 0..<columns {
                            let px = Double(column)*step, py = Double(row)*step
                            if relation.contains(x:viewport.x(px+step/2,width:width),y:viewport.y(py+step/2,height:height),variables:parameters,angleUnit:angle) == true {
                                layer.fill.append(GraphCell(x:px,y:py,width:step+0.2,height:step+0.2))
                            }
                        }
                    }
                }
                for boundary in relation.boundaries {
                    var samples = [Double?](repeating:nil,count:(columns+1)*(rows+1))
                    for row in 0...rows {
                        if Task.isCancelled { return [] }
                        for column in 0...columns {
                            samples[row*(columns+1)+column] = boundary.evaluate(x:viewport.x(Double(column)*step,width:width),y:viewport.y(Double(row)*step,height:height),variables:parameters,angleUnit:angle)
                        }
                    }
                    for row in 0..<rows {
                        for column in 0..<columns {
                            let points = [GraphPoint(x:Double(column)*step,y:Double(row)*step),GraphPoint(x:Double(column+1)*step,y:Double(row)*step),GraphPoint(x:Double(column+1)*step,y:Double(row+1)*step),GraphPoint(x:Double(column)*step,y:Double(row+1)*step)]
                            let values = [samples[row*(columns+1)+column],samples[row*(columns+1)+column+1],samples[(row+1)*(columns+1)+column+1],samples[(row+1)*(columns+1)+column]]
                            var intersections: [GraphPoint] = []
                            for edge in 0..<4 {
                                let next = (edge+1)%4
                                guard let a = values[edge], let b = values[next] else { continue }
                                if a == 0 && b == 0 { layer.segments.append([points[edge],points[next]]); continue }
                                if let point = crossing(points[edge],points[next],a:a,b:b,expression:boundary,viewport:viewport,width:width,height:height,parameters:parameters,angle:angle) { intersections.append(point) }
                            }
                            if intersections.count >= 2 {
                                layer.segments.append([intersections[0],intersections[1]])
                                if intersections.count == 4 { layer.segments.append([intersections[2],intersections[3]]) }
                            }
                        }
                    }
                }
            }
            if markers, !relation.isInequality, let expression=relation.explicitY {
                let report=GraphAnalysis.analyze(expression,xRange:viewport.x(0,width:width)...viewport.x(width,width:width),variables:parameters,angleUnit:angle)
                layer.features=report.roots.compactMap {x in expression.evaluate(x:x,variables:parameters,angleUnit:angle).map {GraphPoint(x:viewport.pixelX(x,width:width),y:viewport.pixelY($0,height:height))}}
                layer.features += report.extrema.map {GraphPoint(x:viewport.pixelX($0.x,width:width),y:viewport.pixelY($0.y,height:height))}
                layer.features += report.inflections.map {GraphPoint(x:viewport.pixelX($0.x,width:width),y:viewport.pixelY($0.y,height:height))}
            }
            layers.append(layer)
        }
        return layers
    }
    private static func explicit(_ expression: GraphExpression, horizontal: Bool, viewport: GraphViewport, width: Double, height: Double, parameters: [String:Double], angle: GraphExpression.AngleUnit) -> [[GraphPoint]] {
        var segments: [[GraphPoint]] = [], current: [GraphPoint] = []
        let length = horizontal ? width : height
        var previous: GraphPoint?
        for pixel in stride(from:0.0,through:length,by:max(1.0,length/1800)) {
            if Task.isCancelled { return [] }
            let input = horizontal ? viewport.x(pixel,width:width) : viewport.y(pixel,height:height)
            guard let value = expression.evaluate(x:horizontal ? input : 0,y:horizontal ? 0 : input,variables:parameters,angleUnit:angle) else {
                if current.count>1 { segments.append(current) }; current=[]; previous=nil; continue
            }
            let point = horizontal ? GraphPoint(x:pixel,y:viewport.pixelY(value,height:height)) : GraphPoint(x:viewport.pixelX(value,width:width),y:pixel)
            guard abs(point.x)<width*100, abs(point.y)<height*100 else { if current.count>1 { segments.append(current) }; current=[]; previous=nil; continue }
            if let prior = previous {
                let midPixel = horizontal ? (prior.x+point.x)/2 : (prior.y+point.y)/2
                let midInput = horizontal ? viewport.x(midPixel,width:width) : viewport.y(midPixel,height:height)
                let midValue = expression.evaluate(x:horizontal ? midInput : 0,y:horizontal ? 0 : midInput,variables:parameters,angleUnit:angle)
                let midOutput = midValue.map { horizontal ? viewport.pixelY($0,height:height) : viewport.pixelX($0,width:width) }
                let linearMid = horizontal ? (prior.y+point.y)/2 : (prior.x+point.x)/2
                if midOutput == nil || abs((midOutput ?? 0)-linearMid)>max(width,height)*0.15 {
                    if current.count>1 { segments.append(current) }; current=[]
                }
            }
            current.append(point); previous=point
        }
        if current.count>1 { segments.append(current) }
        return segments
    }
    private static func crossing(_ p:GraphPoint,_ q:GraphPoint,a:Double,b:Double,expression:GraphExpression,viewport:GraphViewport,width:Double,height:Double,parameters:[String:Double],angle:GraphExpression.AngleUnit)->GraphPoint? {
        if a==0 { return p }; if b==0 { return q }
        guard (a<0) != (b<0) else { return nil }
        var left=p,right=q,fa=a
        var best=p, residual=abs(a)
        for _ in 0..<12 {
            let mid=GraphPoint(x:(left.x+right.x)/2,y:(left.y+right.y)/2)
            guard let value=expression.evaluate(x:viewport.x(mid.x,width:width),y:viewport.y(mid.y,height:height),variables:parameters,angleUnit:angle) else { return nil }
            best=mid; residual=abs(value)
            if value==0 { return mid }
            if (value<0)==(fa<0) { left=mid;fa=value } else { right=mid }
        }
        return residual < max(1e-8,min(abs(a),abs(b))*0.05) ? best : nil
    }
}
