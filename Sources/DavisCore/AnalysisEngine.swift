import Foundation
import DavisFormula
import DavisNumerics

enum AnalysisEngine {
    static func makeOutput(state:inout ProjectState,name:String,spec:DerivationSpec)throws->OutputTarget{
        func table(_ rows:Int,_ names:[String])throws->OutputTarget{
            let id=try state.addTable(name:name,rows:rows,columns:0);var ids:[UUID]=[]
            for n in names{ids.append(try state.addColumn(table:id,name:n))}
            return OutputTarget(table:id,columns:ids)
        }
        switch spec{
        case .columnFormula(let s):return OutputTarget(table:s.table,columns:[s.column])
        case .matrixFormula:return try table(1,["value"])
        case .fit(let s):
            guard let t=state.tables[s.input.table]else{throw EditError("The fit input table does not exist.")}
            return try table(t.rowCount,["x","fit","residual"])
        case .statistics(let s):return try table(s.columns.count,["mean","sd","sem","min","max","median","n"])
        case .fft(let s):guard let t=state.tables[s.table]else{throw EditError("The FFT input table does not exist.")};return try table(t.rowCount,["frequency","real","imaginary"])
        case .fftFilter(let s):guard let t=state.tables[s.input.table]else{throw EditError("The input table does not exist.")};return try table(t.rowCount,["x","y"])
        case .smooth(let s):guard let t=state.tables[s.input.table]else{throw EditError("The input table does not exist.")};return try table(t.rowCount,["x","y"])
        case .differentiate(let s):guard let t=state.tables[s.input.table]else{throw EditError("The input table does not exist.")};return try table(t.rowCount,["x","y"])
        case .interpolate(let s):return try table(s.points,["x","y"])
        case .integrate:return try table(1,["area"])
        case .correlate(let s):guard let t=state.tables[s.table]else{throw EditError("The input table does not exist.")};return try table(max(2*t.rowCount-1,1),["lag","correlation"])
        case .convolve(let s):guard let t=state.tables[s.table]else{throw EditError("The input table does not exist.")};return try table(t.rowCount,["index","value"])
        }
    }
    static func recalculate(_ input:ProjectState)throws->ProjectState{
        var state=input
        if let cycle=formulaCycle(state){
            for d in state.derivations.values where isColumnFormula(d){state.derivations[d.id]?.status = .failed("These formula columns refer to each other: \(cycle)")}
            return state
        }
        for id in state.derivations.keys.sorted(by:{$0.uuidString<$1.uuidString}){
            guard var d=state.derivations[id],d.live else{continue}
            do{try evaluate(&state,&d);d.status = .ok}catch{ d.status = .failed((error as? EditError)?.message ?? error.localizedDescription)}
            state.derivations[id]=d
        }
        return state
    }
    private static func isColumnFormula(_ d:Derivation)->Bool{if case .columnFormula=d.spec{return true};return false}
    private static func formulaCycle(_ state:ProjectState)->String?{
        var nodes:[UUID:(name:String,spec:ColumnFormulaSpec)]=[:]
        for d in state.derivations.values{if case .columnFormula(let s)=d.spec,let t=state.tables[s.table],let c=t.columns.first(where:{$0.id==s.column}){nodes[s.column]=(c.name,s)}}
        func visit(_ start:UUID)->String?{
            var path:[UUID]=[];var seen:Set<UUID>=[];var current:UUID?=start
            while let id=current,!seen.contains(id){seen.insert(id);path.append(id);guard let node=nodes[id],let formula=try?Formula(node.spec.expression)else{return nil};var next:UUID?
                for ref in formula.references{if case .column(let name)=ref,let hit=nodes.first(where:{$0.value.name==name})?.key{next=hit}}
                current=next}
            if let id=current,let at=path.firstIndex(of:id){return path[at...].map{nodes[$0]?.name ?? "?"}.joined(separator:" ← ")+" ← \(nodes[id]?.name ?? "?")"}
            return nil
        }
        for id in nodes.keys.sorted(by:{nodes[$0]!.name>nodes[$1]!.name}){if let c=visit(id){return c}}
        return nil
    }
    static func column(_ state:ProjectState,_ table:UUID,_ id:UUID)throws->[Double]{
        guard let t=state.tables[table],let c=t.columns.first(where:{$0.id==id})else{throw EditError("An input column has been deleted.")}
        guard case .number(let a)=c.values else{throw EditError("An input column is not numeric.")};return a
    }
    static func xy(_ state:ProjectState,_ r:DataRange)throws->(x:[Double],y:[Double]){
        let y=try column(state,r.table,r.y);let x = try r.x.map{try column(state,r.table,$0)} ?? (1...y.count).map{Double($0)}
        var xx:[Double]=[],yy:[Double]=[];for i in y.indices where !y[i].isNaN && (r.rows?.contains(i) ?? true){xx.append(x[i]);yy.append(y[i])};return(xx,yy)
    }
    static func write(_ state:inout ProjectState,_ target:OutputTarget,_ arrays:[[Double]]){
        for (index,values) in arrays.enumerated() where index<target.columns.count{
            guard let c=state.tables[target.table]?.columns.firstIndex(where:{$0.id==target.columns[index]})else{continue}
            var padded=values;let rows=state.tables[target.table]?.rowCount ?? values.count;if padded.count<rows{padded += [Double](repeating:.nan,count:rows-padded.count)}
            state.tables[target.table]?.columns[c].values = .number(Array(padded.prefix(rows)));state.tables[target.table]?.columns[c].revision += 1
        }
    }
    private static func evaluate(_ state:inout ProjectState,_ d:inout Derivation)throws{
        switch d.spec{
        case .columnFormula(let s):
            guard let t=state.tables[s.table],let ci=t.columns.firstIndex(where:{$0.id==s.column})else{throw EditError("The formula column has been deleted.")}
            let formula=try Formula(s.expression);var values:[Double]=[]
            for r in 0..<t.rowCount{values.append(formula.evaluate(CoreFormulaContext(state:state,table:s.table,matrix:nil,row:r+1,column:0,rowCount:t.rowCount)))}
            state.tables[s.table]?.columns[ci].values = .number(values);state.tables[s.table]?.columns[ci].revision += 1
        case .matrixFormula(let s):
            guard var m=state.matrices[s.matrix]else{throw EditError("The matrix has been deleted.")};let formula=try Formula(s.expression)
            for r in 0..<m.rows{for c in 0..<m.columns{m.values[r*m.columns+c]=formula.evaluate(CoreFormulaContext(state:state,table:UUID(),matrix:s.matrix,row:r+1,column:c+1,rowCount:m.rows))}}
            m.formula=s.expression;m.revision+=1;state.matrices[s.matrix]=m
        case .fit(let s):try evaluateFit(&state,&d,s)
        case .statistics(let s):
            var rows:[[Double]]=[];for id in s.columns{let a=try column(state,s.table,id).filter{!$0.isNaN};let q=Statistics.summary(a);rows.append([q.mean,q.sd,q.se,q.min,q.max,q.median,Double(q.n)])}
            write(&state,d.output,transpose(rows));d.result=AnalysisResult(title:d.name,message:"Statistics updated")
        case .fft(let s):
            let re=try column(state,s.table,s.real);let im = try s.imaginary.map{try column(state,s.table,$0)} ?? [Double](repeating:0,count:re.count);let out=FFT.transform(re:re,im:im,inverse:s.inverse)
            let dt=s.interval ?? 1.0;let f=(0..<re.count).map{Double($0)/(Double(re.count)*dt)};write(&state,d.output,[f,out.re,out.im])
        case .fftFilter(let s):
            let (x,y)=try xy(state,s.input);let dt=x.count>1 ? x[1]-x[0] : 1;let kind:FilterKind = s.kind == .low ? .lowPass : s.kind == .high ? .highPass : s.kind == .bandPass ? .bandPass : .bandBlock
            write(&state,d.output,[x,Spectrum.filter(y,dt:dt,kind:kind,f1:s.f1,f2:s.f2,keepDC:s.keepDC)])
        case .smooth(let s):
            let (x,y)=try xy(state,s.input);let out:[Double]
            switch s.method{case .savitzkyGolay(let l,let r,let o):out=Smoothing.savitzkyGolay(y,left:l,right:r,order:o);case .movingAverage(let p):out=Smoothing.movingAverage(y,points:p);case .fft(let p):out=Smoothing.fft(y,dt:x.count>1 ? x[1]-x[0] : 1,points:p)}
            write(&state,d.output,[x,out])
        case .interpolate(let s):
            let (x,y)=try xy(state,s.input);guard let interp=Interpolant(x:x,y:y,method:s.method == .linear ? .linear : s.method == .cubic ? .cubicNatural : .akima)else{throw EditError("The data cannot be interpolated.")}
            let xs=(0..<s.points).map{s.from+(s.to-s.from)*Double($0)/Double(max(s.points-1,1))};write(&state,d.output,[xs,xs.map{interp.value(at:$0)}])
        case .integrate(let s):
            let (x,y)=try xy(state,s.input);write(&state,d.output,[[Calculus.trapezoid(x:x,y:y)]]);d.result=AnalysisResult(title:d.name,statistics:["area":Calculus.trapezoid(x:x,y:y)])
        case .differentiate(let s):let(x,y)=try xy(state,s.input);write(&state,d.output,[x,Calculus.differentiate(x:x,y:y)])
        case .correlate(let s):
            let x=try column(state,s.table,s.x);let y = try s.y.map{try column(state,s.table,$0)} ?? x;let out=Signal.correlate(x,y);write(&state,d.output,[out.lags.map{Double($0)},out.values])
        case .convolve(let s):
            let a=try column(state,s.table,s.signal),b=try column(state,s.table,s.response);let out=s.operation == .convolve ? Signal.convolveSame(a,b) : Signal.deconvolve(a,b);write(&state,d.output,[(0..<out.count).map{Double($0)},out])
        }
    }
    private static func transpose(_ rows:[[Double]])->[[Double]]{guard let n=rows.first?.count else{return[]};return (0..<n).map{c in rows.map{$0[c]}}}
}
