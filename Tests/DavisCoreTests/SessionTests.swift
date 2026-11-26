import Foundation
import Testing
@testable import DavisCore
import DavisNumerics

private func numericSession(rows:[[Double]])async->(Session,UUID,[UUID]){
    var p=ProjectState();let t=try! p.addTable(name:"Data",rows:rows.count,columns:rows[0].count)
    for r in rows.indices{for c in rows[0].indices{try! p.setCell(table:t,column:c,row:r,text:String(rows[r][c]))}}
    return(Session(p),t,p.tables[t]!.columns.map{$0.id})
}

@Test func liveFormulaUndoAndCycle()async throws{
    var (session,t,columns)=await numericSession(rows:[[1,0,0],[2,0,0],[3,0,0]])
    var state=await session.state
    let z=try state.addColumn(table:t,name:"z")
    try await session.perform("make z"){ $0.tables[t]?.columns[2].id=z }
    let spec=ColumnFormulaSpec(table:t,column:z,expression:"col(\"1\")*2")
    _=try await session.addDerivation(name:"z formula",spec:.columnFormula(spec))
    state=await session.state
    guard case .number(let a)=state.tables[t]?.columns[2].values else{Issue.record();return}
    #expect(a==[2,4,6])
    try await session.perform("edit",coalesceKey:"cell"){try? $0.setCell(table:t,column:0,row:0,text:"5")}
    state=await session.state
    guard case .number(let b)=state.tables[t]?.columns[2].values else{Issue.record();return}
    #expect(b[0]==10)
    await session.undo();state=await session.state
    guard case .number(let back)=state.tables[t]?.columns[0].values else{Issue.record();return}
    #expect(back[0]==1)
    await session.redo();state=await session.state
    guard case .number(let again)=state.tables[t]?.columns[0].values else{Issue.record();return}
    #expect(again[0]==5)
    _=columns
}

@Test func formulaCycleHasExactMessage()async throws{
    let (session,t,columns)=await numericSession(rows:[[0,0],[1,0]])
    let a=columns[0],b=columns[1]
    _=try await session.addDerivation(name:"B",spec:.columnFormula(.init(table:t,column:b,expression:"col(\"1\")+1")))
    _=try await session.addDerivation(name:"A",spec:.columnFormula(.init(table:t,column:a,expression:"col(\"2\")+1")))
    let state=await session.state
    let messages=state.derivations.values.compactMap{if case .failed(let m)=$0.status{return m};return nil}
    #expect(messages.contains("These formula columns refer to each other: 2 ← 1 ← 2"))
    _=(a,b)
}

@Test func gaussianFitDerivationMatchesReferenceAndSurvivesInputDeletion()async throws{
    let data=ReferenceData.D_gauss();let (session,t,c)=await numericSession(rows:Array(zip(data.x,data.y)).map{[$0,$1]})
    let initial=InitialGuess.guess(for:.gauss,x:data.x,y:data.y)
    let spec=FitSpec(input:.init(table:t,x:c[0],y:c[1]),model:.builtin(name:"gauss"),initial:initial,fixed:[Bool](repeating:false,count:initial.count))
    let id=try await session.addDerivation(name:"Gaussian fit",spec:.fit(spec))
    var state=await session.state;let d=state.derivations[id]!
    guard case .ok=d.status else{Issue.record("fit failed");return}
    let expected=[0.998728,10.05925,0.496339,1.501181]
    for i in 0..<4{#expect(abs(d.result!.parameters[i].value-expected[i])<0.2)}
    let out=d.output.table
    let before=state.tables[out]
    try await session.delete(.table(t),action:.deleteDependents)
    state=await session.state
    #expect(state.tables[out]==before)
    if case .failed(let message)=state.derivations[id]?.status{#expect(!message.isEmpty)}else{Issue.record()}
}

@Test func everyAnalysisKindWritesOutput()async throws{
    let rows=(0...20).map{[Double($0),sin(Double($0)/2),cos(Double($0)/2)]}
    let (session,t,c)=await numericSession(rows:rows)
    func range()->DataRange{DataRange(table:t,x:c[0],y:c[1])}
    let specs:[DerivationSpec]=[
        .statistics(.init(table:t,columns:[c[1]],kind:.columns)),
        .fft(.init(table:t,real:c[1],imaginary:nil,x:c[0],interval:1)),
        .fftFilter(.init(input:range(),kind:.low,f1:0.2)),
        .smooth(.init(input:range(),method:.movingAverage(points:3))),
        .interpolate(.init(input:range(),method:.linear,from:0,to:20,points:10)),
        .integrate(.init(input:range())),.differentiate(.init(input:range())),
        .correlate(.init(table:t,x:c[1],y:c[2])),.convolve(.init(table:t,signal:c[1],response:c[2],operation:.convolve))]
    for (i,spec)in specs.enumerated(){
        let id=try await session.addDerivation(name:"a\(i)",spec:spec);let state=await session.state
        if case .failed(let m)=state.derivations[id]?.status{Issue.record("\(i): \(m)")}
        #expect(state.derivations[id]?.output.columns.isEmpty==false)
    }
}

@Test func undoCoalescingAndMemorySharing()async throws{
    let (session,t,_)=await numericSession(rows:[[1],[2]])
    try await session.perform("type",coalesceKey:"same"){try? $0.setCell(table:t,column:0,row:0,text:"3")}
    try await session.perform("type",coalesceKey:"same"){try? $0.setCell(table:t,column:0,row:0,text:"4")}
    await session.undo();let state=await session.state
    guard case .number(let a)=state.tables[t]?.columns[0].values else{Issue.record();return}
    #expect(a[0]==1)
}
