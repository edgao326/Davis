import DavisCore
import DavisIO
import DavisNumerics
import DavisPlot
import DavisTestSupport
import Foundation
import Testing

@Suite("SampleTests")
struct SampleTests {
    @Test func everySampleBuildsRecomputesAndRenders() throws {
        for desc in SampleBuilder.allDescriptors {
            let built = try #require(SampleBuilder.build(id: desc.id), Comment(rawValue: desc.id))
            #expect(built.workspace.splitVisible)
            #expect(built.workspace.focusedPane == 1)
            for (_, deriv) in built.state.derivations {
                if case .failed(let msg) = deriv.status {
                    Issue.record("Sample \(desc.id) derivation \(deriv.name) failed: \(msg)")
                }
            }
            #expect(!built.state.figures.isEmpty, Comment(rawValue: desc.id))
            for (_, fig) in built.state.figures {
                let scene = SceneBuilder.build(fig, data: built.state)
                let hasSeries = scene.items.contains {
                    if case .series = $0.element { return true }
                    if case .point = $0.element { return true }
                    return false
                }
                #expect(hasSeries, Comment(rawValue: "\(desc.id)/\(fig.name)"))
            }
        }
    }

    @Test func sampleFitsMatchReferenceGoldens() throws {
        // Sample 3: poly2_unweighted
        let s3 = try #require(SampleBuilder.build(id: "fit-error-bars"))
        let d3 = try #require(s3.state.derivations.values.first)
        let r3 = try #require(d3.result)
        let expected3 = Goldens.doubles("poly2_unweighted.coefficients_a0_first")
        #expect(r3.parameters.count == expected3.count)
        for (actual, exp) in zip(r3.parameters.map(\.value), expected3) {
            #expect(abs(actual - exp) <= 1e-6 * max(1.0, abs(exp)))
        }

        // Sample 5: fit_exp_decay
        let s5 = try #require(SampleBuilder.build(id: "exponential-decay"))
        let d5 = try #require(s5.state.derivations.values.first)
        let r5 = try #require(d5.result)
        let expected5 = Goldens.doubles("fit_exp_decay.parameters")
        #expect(r5.parameters.count == expected5.count)
        for (actual, exp) in zip(r5.parameters.map(\.value), expected5) {
            #expect(abs(actual - exp) <= 1e-4 * max(1.0, abs(exp)))
        }

        // Sample 6: fit_two_gauss
        let s6 = try #require(SampleBuilder.build(id: "multi-peak"))
        let d6 = try #require(s6.state.derivations.values.first)
        let r6 = try #require(d6.result)
        let expected6 = Goldens.doubles("fit_two_gauss.parameters")
        #expect(r6.parameters.count == expected6.count)
        for (actual, exp) in zip(r6.parameters.map(\.value), expected6) {
            #expect(abs(actual - exp) <= 1e-3 * max(1.0, abs(exp)))
        }
    }

    @Test func regeneratedSamplesMatchCommittedFilesByteForByte() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/DavisUI/Resources", isDirectory: true)
        let samplesDir = root.appendingPathComponent("Samples", isDirectory: true)
        let dataDir = root.appendingPathComponent("SampleData", isDirectory: true)

        let allIDs = SampleBuilder.allDescriptors.map(\.id) + SampleBuilder.tutorialVariantIDs
        for id in allIDs {
            let built = try #require(SampleBuilder.build(id: id))
            let files = try ProjectCodec.encode(
                built.state, workspace: built.workspace, savedDate: SampleBuilder.fixedDate)
            let pkg = samplesDir.appendingPathComponent("\(id).davis", isDirectory: true)
            for (relPath, expectedData) in files {
                let committed = try Data(contentsOf: pkg.appendingPathComponent(relPath))
                #expect(committed == expectedData, Comment(rawValue: "\(id)/\(relPath)"))
            }
        }

        for (name, expectedData) in SampleBuilder.sampleDataFiles() {
            let committed = try Data(contentsOf: dataDir.appendingPathComponent(name))
            #expect(committed == expectedData, Comment(rawValue: "SampleData/\(name)"))
        }
    }
}
