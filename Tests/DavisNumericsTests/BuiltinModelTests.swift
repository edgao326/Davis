import Testing
@testable import DavisNumerics

@Test func builtinModelFormulasAndParametersMatchLegacyTables() {
    #expect(BuiltinModel.linear.formula == "A*x+B")
    #expect(BuiltinModel.linear.parameterNames == ["A", "B"])
    #expect(BuiltinModel.polynomial(order: 2).formula == "a0+a1*x+a2*x^2")
    #expect(BuiltinModel.expGrowth.formula == "y0+A*exp(x/t)")
    #expect(BuiltinModel.expDecay1.formula == "y0+A*exp(-x/t)")
    #expect(BuiltinModel.expDecay2.formula == "y0+A1*exp(-x/t1)+A2*exp(-x/t2)")
    #expect(BuiltinModel.expDecay3.formula == "y0+A1*exp(-x/t1)+A2*exp(-x/t2)+A3*exp(-x/t3)")
    #expect(BuiltinModel.boltzmann.formula == "(A1-A2)/(1+exp((x-x0)/dx))+A2")
    #expect(BuiltinModel.gauss.formula == "y0+A*sqrt(2/PI)/w*exp(-2*((x-xc)/w)^2)")
    #expect(BuiltinModel.gaussAmp.formula == "y0+A*exp(-(x-xc)^2/(2*w^2))")
    #expect(BuiltinModel.lorentz.formula == "y0+2*A/PI*w/(4*(x-xc)^2+w^2)")
    #expect(BuiltinModel.multiGauss(count: 2).parameterNames == ["y0", "A1", "xc1", "w1", "A2", "xc2", "w2"])
    #expect(BuiltinModel.multiLorentz(count: 2).parameterNames == ["y0", "A1", "xc1", "w1", "A2", "xc2", "w2"])
    for model in BuiltinModel.allCases {
        #expect(model.parameterNames.count == model.parameterMeaning.count)
        #expect(!model.formula.isEmpty)
    }
}
