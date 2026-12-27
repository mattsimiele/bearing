import SwiftUI
import WidgetKit

struct TodayEntry: TimelineEntry {
    let date: Date
    let workload: Workload?
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date:Date(),workload:Workload(updated:Date(),remaining:4,minutes:75,titles:["Review invoices","Plan tomorrow"]))
    }

    func current() -> TodayEntry {
        let snapshot = WidgetCache.read()
        let today = snapshot.map { Calendar.current.isDateInToday($0.updated) } ?? false
        return TodayEntry(date:Date(),workload:today ? snapshot : nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(context.isPreview ? placeholder(in:context) : current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let now = current()
        let midnight = Calendar.current.dateInterval(of:.day,for:now.date)!.end
        let entries = [now, TodayEntry(date:midnight,workload:nil)]
        completion(Timeline(entries:entries,policy:.after(now.date.addingTimeInterval(1800))))
    }
}

struct TodayPanel: View {
    @Environment(\.widgetFamily) var family
    let entry: TodayEntry
    var body: some View {
        VStack(alignment:.leading,spacing:5) {
            HStack {
                Label("Today",systemImage:"location.north.fill").font(.headline)
                Spacer()
                Link(destination:URL(string:"bearing://capture")!) {
                    Image(systemName:"plus.circle.fill").font(.title2)
                }.accessibilityLabel("Quick add task")
            }.foregroundStyle(Color(red:0.58,green:0.78,blue:1))
            if let work = entry.workload {
                HStack(spacing:12) {
                    VStack(alignment:.leading,spacing:1) {
                        Text("\(work.remaining) left").font(.title2.bold()).monospacedDigit()
                        Text("\(work.minutes)m timed").font(.caption)
                    }
                    if family == .systemMedium {
                        Divider().overlay(.gray)
                        VStack(alignment:.leading,spacing:4) {
                            if work.remaining == 0 { Text("All clear") }
                            ForEach(work.titles.indices,id:\.self) { i in
                                Text("○  "+work.titles[i]).lineLimit(1)
                            }
                        }.font(.caption)
                    }
                }.frame(maxHeight:.infinity)
                Text(work.updated,style:.time).font(.caption2).foregroundStyle(.secondary)
                    .accessibilityLabel("Updated \(work.updated.formatted(date:.omitted,time:.shortened))")
            } else {
                Spacer()
                Text("Open Bearing to refresh").font(.subheadline)
                Spacer()
            }
        }.foregroundStyle(.white).privacySensitive()
        .widgetURL(URL(string:"bearing://today"))
        .containerBackground(for:.widget) {Color(red:0.055,green:0.09,blue:0.15)}
    }
}

@main struct BearingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"BearingToday",provider:TodayProvider()) { entry in
            TodayPanel(entry:entry)
        }
        .configurationDisplayName("Bearing Today")
        .description("Remaining tasks and timed workload. Tap + to capture a task.")
        .supportedFamilies([.systemSmall,.systemMedium])
    }
}
