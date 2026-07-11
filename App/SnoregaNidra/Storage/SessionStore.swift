import Foundation
import SnoregaNidraKit
import SwiftData

/// One night's record. The full report is stored as JSON so the SwiftData
/// schema stays decoupled from the core package's types.
@Model
final class SessionRecord {
    var startedAt: Date
    var wakeTime: Date
    var score: Int
    var reportData: Data

    init(report: SleepSessionReport) {
        startedAt = report.startedAt
        wakeTime = report.wakeTime
        score = report.score
        reportData = (try? JSONEncoder().encode(report)) ?? Data()
    }

    var report: SleepSessionReport? {
        try? JSONDecoder().decode(SleepSessionReport.self, from: reportData)
    }
}
