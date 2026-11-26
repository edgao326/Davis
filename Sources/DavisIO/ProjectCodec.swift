import Foundation
import DavisCore

public struct ProjectLoadResult { public var state:ProjectState; public var warnings:[String] }
public enum ProjectCodec {
    public static func save(_ state:ProjectState,to url:URL)throws{
        let fm=FileManager.default;try fm.createDirectory(at:url.appendingPathComponent("data"),withIntermediateDirectories:true)
        var copy=state;copy.formatVersion=1
        for table in state.tables.values{for column in table.columns.valuesArray(){
            if case .number(let a)=column.values{var data=Data();for v in a{var x=v;withUnsafeBytes(of:&x){data.append(contentsOf:$0)}};try data.write(to:url.appendingPathComponent("data/\(column.id.uuidString).bin"))}
        }}
        let manifest=try JSONEncoder().encode(copy);try manifest.write(to:url.appendingPathComponent("manifest.json"))
    }
    public static func load(_ url:URL)throws->ProjectLoadResult{
        let data=try Data(contentsOf:url.appendingPathComponent("manifest.json"));var state=try JSONDecoder().decode(ProjectState.self,from:data)
        guard state.formatVersion == 1 else{throw EditError("This project uses a newer format and cannot be opened.")}
        var warnings:[String]=[]
        for table in state.tables.values{for c in table.columns.indices{
            if case .number(let a)=table.columns[c].values{
                let file=url.appendingPathComponent("data/\(table.columns[c].id.uuidString).bin")
                if let raw=try?Data(contentsOf:file),raw.count>=a.count*8{var out:[Double]=[];for i in 0..<a.count{out.append(raw.subdata(in:i*8..<(i+1)*8).withUnsafeBytes{$0.load(as:Double.self)})};state.tables[table.id]?.columns[c].values = .number(out)}
                else{warnings.append("Missing data file for column \(table.columns[c].name).")}
            }
        }}
        return ProjectLoadResult(state:state,warnings:warnings)
    }
}
extension Table{func columnsValues()->[Column]{columns}}
extension Array where Element == Column{func valuesArray()->[Column]{self}}
