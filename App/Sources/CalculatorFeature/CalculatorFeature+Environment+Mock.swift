import Foundation
/// DEBUG-only mock factories for `CalculatorFeature.Environment`.
///
/// Use these in unit tests and SwiftUI previews instead of inline closures.
#if DEBUG
import AppDomain
import Darwin      // exp
import Domain      // CompartmentalModel, BiokineticsSimulationPlan
import ReactiveConcurrency
import FP          // DeferredTask
import Localization
import Solver      // Solver.solve

// Mock solver — exponential decay per compartment
private func mockDecay(plan: BiokineticsSimulationPlan, model: CompartmentalModel) -> Publisher<[[Double]], Error> {
    let n = model.compartments.count
    let steps = plan.stepCount + 1
    return Publisher.future {
        .success((0..<steps).map { step -> [Double] in
            let t = Double(step) * plan.step
            return (0..<n).map { idx -> Double in
                let k = 0.05 + Double(idx) * 0.03
                return max(0, exp(-k * t) - Double(idx) * 0.1)
            }
        })
    }
}
private let mockSolve: @Sendable (BiokineticsSimulationPlan, CompartmentalModel) -> Publisher<[[Double]], Error> = mockDecay


public extension CalculatorFeature.Environment {

    /// Returns plausible exponential-decay curves for every solve request.
    static var alwaysSucceed: CalculatorFeature.Environment {
        .init(solve: mockSolve, formatDouble: { v, dp in String(format: "%.\(dp)f", v) }, number: numberCodec(NumberSymbols(decimalSeparator: ".")), formatScientific: { v, dp in String(format: "%.\(dp)e", v) }, formatInteger: { String($0) }, formatSignificant: { String(format: "%.4g", $0) }, localized: L.localizer(Locale(identifier: "en")))
    }

    /// Returns the provided data for every solve request, ignoring the plan and model.
    static func succeeds(with data: [[Double]]) -> CalculatorFeature.Environment {
        .init(solve: { _, _ in Publisher.future { .success(data) } }, formatDouble: { v, dp in String(format: "%.\(dp)f", v) }, number: numberCodec(NumberSymbols(decimalSeparator: ".")), formatScientific: { v, dp in String(format: "%.\(dp)e", v) }, formatInteger: { String($0) }, formatSignificant: { String(format: "%.4g", $0) }, localized: L.localizer(Locale(identifier: "en")))
    }

    static var alwaysFails: CalculatorFeature.Environment {
        .init(solve: { _, _ in Publisher.future { .success([]) } }, formatDouble: { v, dp in String(format: "%.\(dp)f", v) }, number: numberCodec(NumberSymbols(decimalSeparator: ".")), formatScientific: { v, dp in String(format: "%.\(dp)e", v) }, formatInteger: { String($0) }, formatSignificant: { String(format: "%.4g", $0) }, localized: L.localizer(Locale(identifier: "en")))
    }

    static var realBirchall: CalculatorFeature.Environment {
        .init(solve: { plan, model in
            Solver.solve(
                plan: BiokineticsSimulationPlan(step: plan.step, final: plan.final,
                                               solver: .birchall(composition: .perTime)),
                model: model
            ).map { $0.mapError { $0 as Error } }.eraseToThrowingPublisher()
        }, formatDouble: { v, dp in String(format: "%.\(dp)f", v) }, number: numberCodec(NumberSymbols(decimalSeparator: ".")), formatScientific: { v, dp in String(format: "%.\(dp)e", v) }, formatInteger: { String($0) }, formatSignificant: { String(format: "%.4g", $0) }, localized: L.localizer(Locale(identifier: "en")))
    }
}

#endif
