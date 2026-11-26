import Foundation
import DavisNumerics
import DavisFormula

extension AnalysisEngine{
    static func evaluateFit(_ state:inout ProjectState,_ d:inout Derivation,_ s:FitSpec)throws{
        let (x,y)=try xy(state,s.input)
        let model:FitModel,names:[String]
        switch s.model{
        case .builtin(let name,let order,let count):
            let builtin:BuiltinModel
            switch name{case "linear":builtin = .linear;case "polynomial":builtin = .polynomial(order:order);case "expDecay":builtin = .expDecay1;case "expGrowth":builtin = .expGrowth;case "gauss":builtin = .gauss;case "gaussAmp":builtin = .gaussAmp;case "lorentz":builtin = .lorentz;case "boltzmann":builtin = .boltzmann;case "multiGauss":builtin = .multiGauss(count:count);case "multiLorentz":builtin = .multiLorentz(count:count);default:throw EditError("Unknown built-in fit model.")}
            model=builtin.model();names=builtin.parameterNames
        case .expression(let expression,let parameters):
            names=parameters;model=FitModel(parameterNames:parameters){x,p in
                struct C:EvaluationContext{let x:Double;let p:[Double];let names:[String];var row:Int{1};var rowCount:Int{1}
                    func variable(_ name:String)->Double?{name=="x" ? x : names.firstIndex(of:name).map{p[$0]}}
                    func column(named:String,row:Int)->ColumnLookup{.missing};func tableColumn(table:String,column:String,row:Int)->ColumnLookup{.missing};func cell(i:Int,j:Int)->Double{.nan}}
                return (try?Formula(expression))?.evaluate(C(x:x,p:p,names:parameters)) ?? .nan
            }
        }
        var sigma:[Double]?;if s.weighting == .yError,let id=s.input.yError{sigma=try column(state,s.input.table,id)}
        let outcome=Fitting.fit(FitProblem(x:x,y:y,sigma:sigma,model:model,initial:s.initial,fixed:s.fixed),FitOptions(algorithm:s.scaledLM ? .scaledLevenbergMarquardt : .unscaledLevenbergMarquardt,tolerance:s.tolerance,maxIterations:s.maxIterations,errorScaling:s.scaleErrors ? .automatic : .unscaled))
        guard outcome.status == .success else{if case .failed(let message)=outcome.status{throw EditError(message)};throw EditError("The fit did not converge.")}
        let fitted=x.map{model.value($0,outcome.parameters)};let residual=zip(y,fitted).map{$0-$1};write(&state,d.output,[x,fitted,residual])
        d.result=AnalysisResult(title:d.name,parameters:zip(names,zip(outcome.parameters,outcome.errors)).map{ParameterResult(name:$0.0,value:$0.1.0,error:$0.1.1)},statistics:["chi2":outcome.chi2,"r2":outcome.r2])
    }
}
