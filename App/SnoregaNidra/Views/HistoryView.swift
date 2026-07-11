import SnoregaNidraKit
import SwiftData
import SwiftUI

struct HistoryView: View {
    @Environment(AppModel.self) private var model
    @Query(sort: \SessionRecord.startedAt, order: .reverse) private var records: [SessionRecord]

    var body: some View {
        ZStack {
            WaveBackground()
            VStack(spacing: 0) {
                HStack {
                    Button {
                        model.route = .home
                    } label: {
                        Image(systemName: "chevron.left")
                            .foregroundStyle(Theme.periwinkle)
                    }
                    Spacer()
                    Text("past nights")
                        .font(Theme.sectionFont)
                        .foregroundStyle(Theme.moonlight)
                    Spacer()
                    Color.clear.frame(width: 20)
                }
                .padding(20)

                if records.isEmpty {
                    Spacer()
                    Text("no nights recorded yet")
                        .font(Theme.bodyFont)
                        .foregroundStyle(Theme.periwinkle)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(records) { record in
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        Text(record.startedAt.formatted(date: .abbreviated, time: .omitted))
                                            .font(Theme.bodyFont)
                                            .foregroundStyle(Theme.moonlight)
                                        Spacer()
                                        Text("\(record.score)")
                                            .font(.system(.title3, design: .serif))
                                            .foregroundStyle(Theme.lavender)
                                    }
                                    if let report = record.report {
                                        HypnogramChartView(report: report)
                                            .frame(height: 90)
                                    }
                                }
                                .padding(16)
                                .background(
                                    RoundedRectangle(cornerRadius: 20)
                                        .fill(Theme.indigo.opacity(0.5)))
                                .padding(.horizontal, 20)
                            }
                        }
                        .padding(.bottom, 30)
                    }
                }
            }
        }
    }
}
