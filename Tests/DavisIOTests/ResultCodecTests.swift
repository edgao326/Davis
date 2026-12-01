import DavisCore
import Foundation
import Testing

@Test func parameterWithoutAnErrorSavesAndReadsBack() throws {
    let parameters = [
        ParameterResult(name: "mean", value: 5.2, error: 0.7),
        ParameterResult(name: "median", value: 6.1, error: .nan),
        ParameterResult(name: "mean", value: .nan, error: .nan),
    ]
    let data = try JSONEncoder().encode(parameters)
    let decoded = try JSONDecoder().decode([ParameterResult].self, from: data)
    #expect(decoded[0] == parameters[0])
    #expect(decoded[1].value == 6.1 && decoded[1].error.isNaN)
    #expect(decoded[2].name == "mean" && decoded[2].value.isNaN && decoded[2].error.isNaN)

    let saved = Data(#"{"error":0.5,"name":"a","value":2}"#.utf8)
    #expect(try JSONDecoder().decode(ParameterResult.self, from: saved) == .init(name: "a", value: 2, error: 0.5))
}
