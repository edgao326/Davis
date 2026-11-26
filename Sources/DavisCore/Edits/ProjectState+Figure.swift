import Foundation

public extension ProjectState {
    private func figureOrThrow(_ id:UUID)throws->Figure{guard let f=figures[id]else{throw EditError("That figure does not exist.")};return f}
    private func layerIndex(_ f:Figure,_ id:UUID)throws->Int{guard let i=f.layers.firstIndex(where:{$0.id==id})else{throw EditError("That layer does not exist.")};return i}
    @discardableResult mutating func addLayer(figure id:UUID)throws->UUID{var f=try figureOrThrow(id);let layer=Layer(id:UUID());f.layers.append(layer);f.revision+=1;figures[id]=f;return layer.id}
    mutating func removeLayer(figure id:UUID,layer layerID:UUID)throws{var f=try figureOrThrow(id);let i=try layerIndex(f,layerID);guard f.layers.count>1 else{throw EditError("A figure needs at least one layer.")};f.layers.remove(at:i);f.revision+=1;figures[id]=f}
    mutating func arrangeLayers(figure id:UUID,rows:Int,columns:Int,gap:Double=0.02)throws{
        var f=try figureOrThrow(id);guard rows>0,columns>0,rows*columns>=f.layers.count else{throw EditError("That grid cannot hold the layers.")}
        let w=(1-Double(columns-1)*gap)/Double(columns),h=(1-Double(rows-1)*gap)/Double(rows)
        for i in f.layers.indices{let r=i/columns,c=i%columns;f.layers[i].frame=UnitRect(x:Double(c)*(w+gap),y:Double(r)*(h+gap),width:w,height:h)};f.revision+=1;figures[id]=f
    }
    @discardableResult mutating func addSeries(figure id:UUID,layer layerID:UUID,series:Series)throws->UUID{var f=try figureOrThrow(id);let i=try layerIndex(f,layerID);f.layers[i].series.append(series);f.revision+=1;figures[id]=f;return series.id}
    mutating func removeSeries(figure id:UUID,series seriesID:UUID)throws{var f=try figureOrThrow(id);for i in f.layers.indices{if let j=f.layers[i].series.firstIndex(where:{$0.id==seriesID}){f.layers[i].series.remove(at:j);f.revision+=1;figures[id]=f;return}};throw EditError("That series does not exist.")}
    mutating func updateSeries(figure id:UUID,series seriesID:UUID,_ update:(inout Series)->Void)throws{var f=try figureOrThrow(id);for i in f.layers.indices{if let j=f.layers[i].series.firstIndex(where:{$0.id==seriesID}){update(&f.layers[i].series[j]);f.revision+=1;figures[id]=f;return}};throw EditError("That series does not exist.")}
    mutating func updateAxis(figure id:UUID,layer layerID:UUID,position:HorizontalAxis,_ update:(inout Axis)->Void)throws{var f=try figureOrThrow(id);let i=try layerIndex(f,layerID);switch position{case .bottom:update(&f.layers[i].bottom);case .top:update(&f.layers[i].top)};f.revision+=1;figures[id]=f}
    mutating func updateAxis(figure id:UUID,layer layerID:UUID,position:VerticalAxis,_ update:(inout Axis)->Void)throws{var f=try figureOrThrow(id);let i=try layerIndex(f,layerID);switch position{case .left:update(&f.layers[i].left);case .right:update(&f.layers[i].right)};f.revision+=1;figures[id]=f}
    @discardableResult mutating func addAnnotation(figure id:UUID,layer layerID:UUID,annotation:Annotation)throws->UUID{var f=try figureOrThrow(id);let i=try layerIndex(f,layerID);f.layers[i].annotations.append(annotation);f.revision+=1;figures[id]=f;return annotation.id}
    mutating func removeAnnotation(figure id:UUID,annotation annotationID:UUID)throws{var f=try figureOrThrow(id);for i in f.layers.indices{if let j=f.layers[i].annotations.firstIndex(where:{$0.id==annotationID}){f.layers[i].annotations.remove(at:j);f.revision+=1;figures[id]=f;return}};throw EditError("That annotation does not exist.")}
    mutating func applyTheme(figure id:UUID,theme:FigureTheme)throws{var f=try figureOrThrow(id);f.fontFamily=theme.fontFamily;f.baseFontSize=theme.baseFontSize;for li in f.layers.indices{for si in f.layers[li].series.indices{let color=theme.colors[si%max(theme.colors.count,1)];f.layers[li].series[si].style.line.color=color;f.layers[li].series[si].style.symbol.fill=color;f.layers[li].series[si].style.symbol.edge=color;f.layers[li].series[si].style.symbol.shape=theme.symbols[si%max(theme.symbols.count,1)]}};f.revision+=1;figures[id]=f}
    mutating func setFigureSize(figure id:UUID,preset:String)throws{guard let size=FigureTheme.sizePresets.first(where:{$0.name==preset})else{throw EditError("Unknown figure size preset.")};figures[id]?.width=size.width;figures[id]?.height=size.height;figures[id]?.revision+=1}
}
