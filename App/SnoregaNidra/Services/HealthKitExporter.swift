import Foundation
import HealthKit
import SnoregaNidraKit

/// Converts the core's platform-free `HealthSample`s into HKCategorySamples
/// and saves them as sleepAnalysis data.
final class HealthKitExporter: Sendable {
    private let store = HKHealthStore()

    /// Returns true if the export succeeded (or found nothing to export).
    func export(_ report: SleepSessionReport) async -> Bool {
        guard HKHealthStore.isHealthDataAvailable(),
              let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis)
        else { return false }

        do {
            try await store.requestAuthorization(toShare: [sleepType], read: [])
            let samples = HealthKitMapping.samples(for: report).compactMap { sample -> HKCategorySample? in
                guard sample.start < sample.end else { return nil }
                return HKCategorySample(
                    type: sleepType,
                    value: Self.categoryValue(for: sample.kind).rawValue,
                    start: sample.start,
                    end: sample.end)
            }
            guard !samples.isEmpty else { return true }
            try await store.save(samples)
            return true
        } catch {
            return false
        }
    }

    private static func categoryValue(for kind: HealthSampleKind) -> HKCategoryValueSleepAnalysis {
        switch kind {
        case .inBed: .inBed
        case .asleepCore: .asleepCore
        case .asleepDeep: .asleepDeep
        case .awake: .awake
        }
    }
}
