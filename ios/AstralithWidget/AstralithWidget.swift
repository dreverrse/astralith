import WidgetKit
import SwiftUI

private let appGroupId = "group.com.astralith.app"

struct AstralithEntry: TimelineEntry {
    let date: Date
    let totalBalance: String
    let monthlySpending: String
    let updatedAt: String
}

struct AstralithProvider: TimelineProvider {
    func placeholder(in context: Context) -> AstralithEntry {
        AstralithEntry(date: Date(), totalBalance: "$ 7,854.43", monthlySpending: "$ 1,385", updatedAt: "09:30")
    }

    func getSnapshot(in context: Context, completion: @escaping (AstralithEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AstralithEntry>) -> Void) {
        let entry = loadEntry()
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func loadEntry() -> AstralithEntry {
        let defaults = UserDefaults(suiteName: appGroupId)
        return AstralithEntry(
            date: Date(),
            totalBalance: defaults?.string(forKey: "astralith_total_balance") ?? "$ 7,854.43",
            monthlySpending: defaults?.string(forKey: "astralith_monthly_spending") ?? "$ 1,385",
            updatedAt: defaults?.string(forKey: "astralith_updated_at") ?? "--:--"
        )
    }
}

struct AstralithWidgetView: View {
    var entry: AstralithEntry

    var body: some View {
        ZStack {
            Color(red: 0.07, green: 0.07, blue: 0.07)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("ASTRALITH")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.4)
                        .foregroundColor(Color(red: 1.0, green: 0.88, blue: 0.20))
                    Spacer()
                    Text(entry.updatedAt)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(.gray)
                }
                Text("Total balance")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                Text(entry.totalBalance)
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                Text("Spending: \(entry.monthlySpending)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Color(red: 0.17, green: 0.90, blue: 0.65))
                Spacer()
                HStack(spacing: 8) {
                    Link(destination: URL(string: "astralith://quick-send")!) {
                        Text("Send")
                            .font(.system(size: 11, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.white)
                            .foregroundColor(.black)
                            .cornerRadius(12)
                    }
                    Link(destination: URL(string: "astralith://quick-cash")!) {
                        Text("+ Cash")
                            .font(.system(size: 11, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.white.opacity(0.14))
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                }
            }
            .padding(14)
        }
        .widgetURL(URL(string: "astralith://quick-cash")!)
    }
}

@main
struct AstralithWidget: Widget {
    let kind: String = "AstralithWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AstralithProvider()) { entry in
            AstralithWidgetView(entry: entry)
        }
        .configurationDisplayName("Astralith Balance")
        .description("View total balance and log transactions in seconds.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
