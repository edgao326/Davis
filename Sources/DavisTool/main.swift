import Foundation
import DavisNumerics
import DavisCore
import DavisIO

func fail(_ message:String)->Never{FileHandle.standardError.write(Data((message+"\n").utf8));exit(1)}
func six(_ x:Double)->String{String(format:"%.6g",x)}
func demo(){
    let s=ReferenceData.S03();let p=Fitting.polynomial(x:s.x,y:s.y,sigma:nil,order:2,errorScaling:.scaled)
    print("Polynomial fit (order 2) of S03")
    for pair in zip(["a0","a1","a2"],zip(p.parameters,p.errors)){print("  \(pair.0) = \(six(pair.1.0)) ± \(six(pair.1.1))")}
    print("  chi2/dof = \(six(p.chi2/Double(p.dof)))   R2 = \(six(p.r2))")
    let d=ReferenceData.D_exp();let model=BuiltinModel.expDecay1.model();let initial=InitialGuess.guess(for:.expDecay1,x:d.x,y:d.y)
    let f=Fitting.fit(FitProblem(x:d.x,y:d.y,model:model,initial:initial),FitOptions(tolerance:1e-12,maxIterations:10000,errorScaling:.scaled))
    print("Exponential decay fit of D_exp")
    for pair in zip(model.parameterNames,zip(f.parameters,f.errors)){print("  \(pair.0) = \(six(pair.1.0)) ± \(six(pair.1.1))")}
    print("  chi2/dof = \(six(f.chi2/Double(f.dof)))   R2 = \(six(f.r2))")
}
func bench(){
    let clock=ContinuousClock();var x=(0..<10000).map{Double($0)*0.01},y=x.map{sin($0)}
    var t=clock.now;_=FFT.transform(re:y,im:[Double](repeating:0,count:y.count),inverse:false);print("fft10000: \(clock.now-t)")
    t=clock.now;for _ in 0..<100{_=Calculus.differentiate(x:x,y:y)};print("differentiate100x10000: \(clock.now-t)")
    t=clock.now;for _ in 0..<100{_=Smoothing.movingAverage(y,points:11)};print("smooth100x10000: \(clock.now-t)")
}
let args=CommandLine.arguments
if args.count<2{fail("usage: DavisTool <demo|import|info|bench>")}
switch args[1]{
case "demo":demo()
case "bench":bench()
case "import":
    guard args.count>=4,let outIndex=args.firstIndex(of:"--out"),outIndex+1<args.count else{fail("usage: DavisTool import <file> --out <project.davis>")}
    let text=try?String(contentsOfFile:args[2],encoding:.utf8);guard let text else{fail("cannot read input")}
    guard var table=try?TextImporter.importTable(text,name:URL(fileURLWithPath:args[2]).deletingPathExtension().lastPathComponent)else{fail("cannot import input")}
    table.id=UUID();var project=ProjectState();project.tables[table.id]=table;try?project.appendTableNode(table.id)
    do{try ProjectCodec.save(project,to:URL(fileURLWithPath:args[outIndex+1]))}catch{fail("cannot write project")}
case "info":
    guard args.count>=3,let result=try?ProjectCodec.load(URL(fileURLWithPath:args[2]))else{fail("cannot read project")}
    print("tables: \(result.state.tables.count)  matrices: \(result.state.matrices.count)  figures: \(result.state.figures.count)")
    for w in result.warnings{print("warning: \(w)")}
default:fail("unknown subcommand")
}
