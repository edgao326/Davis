import Foundation
import Testing
@testable import DavisCore

@Test func projectJSONRoundTripsEveryModelType() throws {
    var p = ProjectState()
    let folder = try p.addFolder(name:"Data")
    let table = try p.addTable(name:"T",rows:2,columns:2,in:folder)
    let matrix = try p.addMatrix(name:"M",rows:2,columns:2)
    let figure = try p.addFigure(name:"F")
    let note = try p.addNote(name:"N",kind:.python)
    try p.setCell(table:table,column:0,row:0,text:"1");try p.setCell(table:table,column:1,row:0,text:"2")
    try p.setMatrixCell(matrix:matrix,row:0,column:0,value:2)
    p.derivations[UUID()] = Derivation(id:UUID(),name:"d",spec:.integrate(IntegrateSpec(input: DataRange(table: table, x: nil, y: p.tables[table]!.columns[1].id))),output:.init(table:table,columns:[]))
    p.results = [ResultCard(title:"r",result:AnalysisResult(title:"r",parameters:[.init(name:"a",value:1,error:0.1)],statistics:["chi2":1]))]
    p.themes = FigureTheme.builtins
    _ = note
    let data = try JSONEncoder().encode(p)
    let decoded = try JSONDecoder().decode(ProjectState.self,from: data)
    #expect(decoded  == p)
}

@Test func treeEditsHappyAndFailure() throws {
    var p = ProjectState();let f = try p.addFolder(name:"F");let t = try p.addTable(name:"T",in:f)
    #expect(p.parent(of:.table(t))==f)
    try p.rename(.table(t),to:" Data ")
    #expect(p.tables[t]?.name=="Data")
    let other = try p.addFolder(name:"Other");try p.move(.table(t),to:other,at:0)
    #expect(p.parent(of:.table(t))==other)
    let copy = try p.duplicate(.table(t));#expect(copy != .table(t))
    #expect(throws:EditError.self){try p.move(.folder(p.rootFolder),to:other)}
    #expect(throws:EditError.self){try p.delete(.folder(p.rootFolder))}
    #expect(throws:EditError.self){try p.rename(.table(UUID()),to:"x")}
    try p.delete(.table(t));#expect(p.tables[t]==nil)
}

@Test func tableCellRowsAndColumnsEdits() throws {
    var p = ProjectState();let t = try p.addTable(name:"T",rows:3,columns:2)
    try p.setCell(table:t,column:1,row:0,text:"2.5")
    guard case .number(let values) = p.tables[t]?.columns[1].values else{Issue.record();return}
    #expect(values[0]==2.5)
    #expect(throws:EditError.self){try p.setCell(table:t,column:1,row:1,text:"bad")}
    #expect(throws:EditError.self){try p.setCell(table:t,column:5,row:0,text:"1")}
    #expect(throws:EditError.self){try p.setCell(table:t,column:0,row:9,text:"1")}
    try p.setValues(table:t,column:1,values:[1,2,3])
    #expect(throws:EditError.self){try p.setValues(table:t,column:1,values:[1])}
    try p.paste(table:t,at:(row:2,column:2),rows:[["4","5"]])
    #expect(p.tables[t]?.columns.count==4);#expect(p.tables[t]?.rowCount==3)
    try p.clear(table:t,rows:0..<1,columns:[1])
    try p.insertRows(table:t,at:1,count:2);#expect(p.tables[t]?.rowCount==5)
    try p.removeRows(table:t,rows:1..<2);#expect(p.tables[t]?.rowCount==4)
    try p.setRowCount(table:t,rows:2);#expect(p.tables[t]?.rowCount==2)
    #expect(throws:EditError.self){try p.insertRows(table:t,at:9,count:1)}
    #expect(throws:EditError.self){try p.removeRows(table:t,rows:0..<9)}
    #expect(throws:EditError.self){try p.setRowCount(table:t,rows:-1)}
}

@Test func columnPropertyMaskAndToolEdits() throws {
    var p = ProjectState();let t = try p.addTable(name:"T",rows:4,columns:1)
    let added = try p.addColumn(table:t,name:"y");#expect(p.tables[t]?.columns.count==2)
    let inserted = try p.insertColumn(table:t,at:0,name:"first");#expect(p.tables[t]?.columns.first?.id==inserted)
    try p.moveColumn(table:t,from:0,to:2);#expect(p.tables[t]?.columns[2].id==inserted)
    try p.setColumnName(table:t,column:2,name:" x ")
    #expect(p.tables[t]?.columns[2].name=="x")
    try p.setColumnComment(table:t,column:2,comment:"c");try p.setColumnRole(table:t,column:2,role:.x)
    try p.setColumnFormat(table:t,column:2,format:.decimal(places:2));try p.setColumnWidth(table:t,column:2,width:120)
    try p.setColumnType(table:t,column:2,type:"text");try p.setColumnType(table:t,column:2,type:"number")
    #expect(throws:EditError.self){try p.setColumnType(table:t,column:2,type:"bogus")}
    try p.mask(table:t,column:2,rows:0..<2);#expect((p.tables[t]?.columns[2].masked.contains(0) ?? false) == true)
    try p.unmask(table:t,column:2,rows:0..<1);#expect((p.tables[t]?.columns[2].masked.contains(0) ?? true) == false)
    try p.clearMasks(table:t,column:2);#expect((p.tables[t]?.columns[2].masked.ranges.isEmpty) ?? false)
    try p.fill(table:t,columns:[0],with:.rowNumbers);try p.fill(table:t,columns:[1],with:.random(seed:42))
    try p.normalize(table:t,columns:[0]);try p.sort(table:t,columns:[0,1],by:0,ascending:false,together:true)
    try p.removeColumns(table:t,columns:[1]);#expect(p.tables[t]?.columns.count==2)
    #expect(throws:EditError.self){try p.removeColumns(table:t,columns:[9])}
    #expect(added != inserted)
}

@Test func matrixEditsHappyAndFailure() throws {
    var p = ProjectState();let m = try p.addMatrix(name:"M",rows:2,columns:2)
    try p.setMatrixCell(matrix:m,row:0,column:0,value:2);try p.setMatrixCell(matrix:m,row:1,column:1,value:2);try p.setMatrixCell(matrix:m,row:0,column:1,value:0);try p.setMatrixCell(matrix:m,row:1,column:0,value:0)
    #expect(try p.determinant(matrix:m)==4)
    try p.invert(matrix:m);#expect(p.matrices[m]?.values[0]==0.5)
    try p.transpose(matrix:m);try p.mirrorHorizontally(matrix:m);try p.mirrorVertically(matrix:m)
    try p.setMatrixSize(matrix:m,rows:3,columns:3);#expect(p.matrices[m]?.values.count==9)
    try p.setMatrixCoordinates(matrix:m,xFrom:0,xTo:2,yFrom:0,yTo:2)
    #expect(throws:EditError.self){try p.setMatrixCell(matrix:m,row:9,column:0,value:1)}
    #expect(throws:EditError.self){try p.setMatrixSize(matrix:m,rows:0,columns:1)}
    #expect(throws:EditError.self){try p.setMatrixCoordinates(matrix:m,xFrom:2,xTo:1,yFrom:0,yTo:1)}
    let table = try p.matrixToTable(matrix:m);#expect(p.tables[table]?.columns.count==3)
    let back = try p.tableToMatrix(table:table);#expect(p.matrices[back]?.rows==3)
}

@Test func figureEditsPlotFactoryAndDerivedDependents() throws {
    var p = ProjectState();let t = try p.addTable(name:"T",rows:2,columns:2);let table = p.tables[t]!
    let series = PlotFactory.series(kind:.line,table:table,columns:[table.columns[1].id])[0]
    #expect(series.label==table.columns[1].name)
    #expect(PlotFactory.xColumn(for:1,in:table)?.id==table.columns[0].id)
    let f = try p.addFigure(name:"F");let layer = try p.addLayer(figure:f)
    try p.arrangeLayers(figure:f,rows:1,columns:2)
    let sid = try p.addSeries(figure:f,layer:layer,series:series)
    try p.updateSeries(figure:f,series:sid){$0.label = "new"}
    try p.updateAxis(figure:f,layer:layer,position:.bottom){$0.title = "x"}
    try p.updateAxis(figure:f,layer:layer,position:.left){$0.scale = .log10}
    let aid = try p.addAnnotation(figure:f,layer:layer,annotation:.text(.init(text:"a")))
    #expect(p.dependents(of:.table(t))==[.figure(f)])
    try p.applyTheme(figure:f,theme:.monochrome);try p.setFigureSize(figure:f,preset:"Screen")
    try p.removeAnnotation(figure:f,annotation:aid);try p.removeSeries(figure:f,series:sid)
    #expect(throws:EditError.self){try p.removeSeries(figure:f,series:sid)}
    #expect(throws:EditError.self){try p.removeAnnotation(figure:f,annotation:aid)}
    try p.removeLayer(figure:f,layer:layer)
    #expect(throws:EditError.self){try p.removeLayer(figure:f,layer:p.figures[f]!.layers[0].id)}
}
