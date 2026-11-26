import Foundation
import DavisCore

public struct TextImportOptions { public var delimiter:String?; public var decimalComma=false; public var skipLines=0; public var firstRowHeaders=true }
public enum TextImporter {
    public static func detect(_ text:String)->TextImportOptions{
        let line=text.split(whereSeparator:\.isNewline).first.map(String.init) ?? "";let comma=line.filter{$0==","}.count,semi=line.filter{$0==";"}.count,tab=line.filter{$0=="\t"}.count
        if semi>comma && semi>0{return TextImportOptions(delimiter:";",decimalComma:line.contains(","),firstRowHeaders:true)}
        if tab>0{return TextImportOptions(delimiter:"\t")}
        if comma>0{return TextImportOptions(delimiter:",")}
        return TextImportOptions(delimiter:nil)
    }
    public static func importTable(_ text:String,name:String="Import")throws->Table{
        let options=detect(text);var lines=text.replacingOccurrences(of:"\r\n",with:"\n").split(separator:"\n",omittingEmptySubsequences:false).map(String.init)
        lines=lines.filter{!$0.trimmingCharacters(in:.whitespaces).isEmpty && !$0.hasPrefix("#")};guard !lines.isEmpty else{throw EditError("The text contains no data.")}
        let rows=lines.map{split($0,options:options)};let header=options.firstRowHeaders ? rows[0] : [];let data=options.firstRowHeaders ? Array(rows.dropFirst()) : rows
        let cols=data.map{$0.count}.max() ?? 0;var columns:[Column]=[]
        for c in 0..<cols{
            let values=data.map{$0.count>c ? cleaned($0[c],decimalComma:options.decimalComma) : ""};let numeric=values.allSatisfy{$0.isEmpty || $0=="NA" || Double($0) != nil}
            if numeric{columns.append(Column(id:UUID(),name:c<header.count ? header[c] : "\(c+1)",role:c==0 ? .x : .y,values:.number(values.map{Double($0) ?? .nan})))}else{columns.append(Column(id:UUID(),name:c<header.count ? header[c] : "\(c+1)",role:c==0 ? .x : .y,values:.text(values)))}
        }
        return Table(id:UUID(),name:name,columns:columns,rowCount:data.count)
    }
    private static func cleaned(_ s:String,decimalComma:Bool)->String{var x=s.trimmingCharacters(in:.whitespaces).trimmingCharacters(in:CharacterSet(charactersIn:"\""));if decimalComma{x=x.replacingOccurrences(of:",",with:".")};return x=="NA" ? "" : x}
    private static func split(_ line:String,options:TextImportOptions)->[String]{
        if let d=options.delimiter{return line.components(separatedBy:d).map{$0.trimmingCharacters(in:.whitespaces)}}
        return line.split{$0==" "||$0=="\t"}.map(String.init)
    }
}
public enum TextExporter {
    public static func csv(_ table:Table)->String{
        var out=table.columns.map{$0.name}.joined(separator:",")+"\n"
        for r in 0..<table.rowCount{out += table.columns.map{cell($0,r)}.joined(separator:",")+"\n"};return out
    }
    static func cell(_ c:Column,_ r:Int)->String{switch c.values{case .number(let a),.date(let a):return r<a.count && !a[r].isNaN ? String(a[r]):"";case .text(let a):return r<a.count ? a[r]:""}}
}
public enum LatexTable {
    public static func export(_ table:Table)->String{
        var out="\\begin{tabular}{"+String(repeating:"c",count:table.columns.count)+"}\n"+table.columns.map{$0.name}.joined(separator:" & ")+" \\\\\n\\hline\n"
        for r in 0..<table.rowCount{out += table.columns.map{TextExporter.cell($0,r)}.joined(separator:" & ")+" \\\\\n"};return out+"\\end{tabular}\n"
    }
}
