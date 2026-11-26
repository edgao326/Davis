import Foundation

public struct UndoEntry: Equatable { public var label:String; public var coalesceKey:String?; public var date:Date; public var before:ProjectState; public var after:ProjectState }
public enum DeleteAction: Equatable { case deleteDependents, freezeOutputs, cancel }

public actor Session {
    public private(set) var state: ProjectState
    private var undoStack:[UndoEntry]=[]; private var redoStack:[UndoEntry]=[]
    public init(_ state:ProjectState=ProjectState()){self.state=state}
    public var canUndo:Bool{!undoStack.isEmpty};public var canRedo:Bool{!redoStack.isEmpty}
    public func perform(_ label:String,coalesceKey:String?=nil,_ edit:(inout ProjectState)throws->Void)throws{
        let before=state;var after=state;try edit(&after);after=try AnalysisEngine.recalculate(after)
        if let key=coalesceKey,let last=undoStack.last,last.coalesceKey==key,Date().timeIntervalSince(last.date)<1{
            undoStack[undoStack.count-1]=UndoEntry(label:last.label,coalesceKey:key,date:Date(),before:last.before,after:after)
        }else{undoStack.append(UndoEntry(label:label,coalesceKey:coalesceKey,date:Date(),before:before,after:after))}
        redoStack.removeAll();state=after
    }
    public func undo(){guard let entry=undoStack.popLast()else{return};redoStack.append(entry);state=entry.before}
    public func redo(){guard let entry=redoStack.popLast()else{return};undoStack.append(entry);state=entry.after}
    public func addDerivation(name:String,spec:DerivationSpec)throws->UUID{
        let id=UUID();let output=try AnalysisEngine.makeOutput(state:&state,name:name,spec:spec)
        let d=Derivation(id:id,name:name,spec:spec,output:output);state.derivations[id]=d;state=try AnalysisEngine.recalculate(state);return id
    }
    public func recalculate()throws{state=try AnalysisEngine.recalculate(state)}
    public func dependentsBeforeDelete(_ node:NodeRef)->[NodeRef]{state.dependents(of:node)}
    public func delete(_ node:NodeRef,action:DeleteAction)throws{
        guard action != .cancel else{return}
        if action == .freezeOutputs{for d in state.derivations.values{state.derivations[d.id]?.live=false}}
        try state.delete(node);state=try AnalysisEngine.recalculate(state)
    }
}
