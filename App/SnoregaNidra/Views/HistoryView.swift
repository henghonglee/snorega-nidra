import SwiftData
import SwiftUI

struct HistoryView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SessionRecord.wakeTime, order: .reverse) private var records: [SessionRecord]

    @State private var path: [PersistentIdentifier] = []
    @State private var summaryCache: [PersistentIdentifier: NightSummary] = [:]
    @State private var deletionCandidate: NightSummary?
    @State private var showsDeleteConfirmation = false

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                WaveBackground()
                VStack(spacing: 0) {
                    header
                    if records.isEmpty {
                        Spacer()
                        HistoryEmptyState()
                        Spacer()
                    } else {
                        historyList
                    }
                }
            }
            .navigationDestination(for: PersistentIdentifier.self) { id in
                if let summary = summaryCache[id] {
                    NightDetailView(summary: summary, onRequestDelete: requestDeletion)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .onChange(of: recordCacheKeys, initial: true) { _, _ in rebuildSummaryCache() }
        .confirmationDialog(
            deletionTitle,
            isPresented: $showsDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Delete local record", role: .destructive, action: deleteCandidate)
            Button("Cancel", role: .cancel) { deletionCandidate = nil }
        } message: {
            Text("This removes the night from Snorega Nidra only. Its sleep samples stay in Apple Health; use the Health app to manage them.")
        }
    }

    private var header: some View {
        HStack {
            Button {
                model.route = .home
            } label: {
                Image(systemName: "chevron.left")
                    .foregroundStyle(Theme.periwinkle)
                    .frame(width: 24, height: 32)
            }
            .accessibilityIdentifier("historyBack")
            Spacer()
            Text("past nights")
                .font(Theme.sectionFont)
                .foregroundStyle(Theme.moonlight)
                .accessibilityIdentifier("historyTitle")
            Spacer()
            Button {
                model.route = .snoreAnalytics
            } label: {
                Image(systemName: "waveform.path.ecg")
                    .foregroundStyle(Theme.dawnRose)
                    .frame(width: 24, height: 32)
            }
            .accessibilityIdentifier("historySnoreInsights")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    private var historyList: some View {
        List {
            HistoryTrendsHeader(digest: HistoryDigest(summaries: summaries))
                .listRowInsets(EdgeInsets(top: 8, leading: 20, bottom: 18, trailing: 20))
                .historyListRow()

            ForEach(months) { month in
                HistoryMonthSection(month: month, onDelete: requestDeletion)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private var recordCacheKeys: [HistoryRecordCacheKey] {
        records.map {
            HistoryRecordCacheKey(
                id: $0.persistentModelID,
                wakeTime: $0.wakeTime,
                score: $0.score,
                reportData: $0.reportData)
        }
    }

    private var summaries: [NightSummary] {
        records.compactMap { summaryCache[$0.persistentModelID] }
    }

    private var months: [HistoryMonth] {
        HistoryMonth.group(summaries)
    }

    private var deletionTitle: String {
        guard let date = deletionCandidate?.wakeDate else { return "Delete this night?" }
        return "Delete \(date.formatted(date: .complete, time: .omitted))?"
    }

    private func rebuildSummaryCache() {
        summaryCache = Dictionary(uniqueKeysWithValues: records.map {
            ($0.persistentModelID, NightSummary(record: $0))
        })
    }

    private func requestDeletion(_ summary: NightSummary) {
        deletionCandidate = summary
        showsDeleteConfirmation = true
    }

    private func deleteCandidate() {
        guard let candidate = deletionCandidate,
              let record = records.first(where: { $0.persistentModelID == candidate.id })
        else {
            deletionCandidate = nil
            return
        }

        if path.last == candidate.id {
            path.removeLast()
        }
        modelContext.delete(record)
        deletionCandidate = nil
    }
}
