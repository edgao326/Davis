import Foundation
import Testing
import DavisCore
import DavisIO

@Test func projectRoundTripVersionAndWarning()throws{
    var p=ProjectState();let t=try p.addTable(name:"T",rows:2,columns:1);try p.setCell(table:t,column:0,row:0,text:"1.25")
    let url=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString+".davis");try ProjectCodec.save(p,to:url);let loaded=try ProjectCodec.load(url);#expect(loaded.state.tables[t]?.columns[0] == p.tables[t]?.columns[0]);#expect(loaded.warnings.isEmpty)
    try FileManager.default.removeItem(at:url.appendingPathComponent("data/\(p.tables[t]!.columns[0].id.uuidString).bin"));let missing=try ProjectCodec.load(url);#expect(missing.warnings.count==1)
    var bad=p;bad.formatVersion=2;try JSONEncoder().encode(bad).write(to:url.appendingPathComponent("manifest.json"));#expect(throws:EditError.self){_ = try ProjectCodec.load(url)}
}
@Test func textImportExportAndLatex()throws{
    let table=try TextImporter.importTable("x;y\n1,5;2,5\n3,5;4,5\n",name:"T");#expect(table.rowCount==2)
    let csv=TextExporter.csv(table);#expect(csv.contains("x,y"))
    #expect(LatexTable.export(table).contains("\\begin{tabular}"))
}
