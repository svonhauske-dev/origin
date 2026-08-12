import WidgetKit
import SwiftUI

// MARK: - Timeline

struct DoseEntry: TimelineEntry {
    let date: Date
    let dose: NextDose?
    let action: DoseAction // what this entry's button does, resolved at render time
    let justLogged: Bool   // the shown slot was just quick-logged, awaiting reconcile
    let isStale: Bool      // snapshot describes a day that is no longer today
}

struct Provider: TimelineProvider {
    private func makeEntry() -> DoseEntry {
        let dose = loadNextDose() ?? sampleDose()
        var action = dose.declaredAction
        // The app bakes the action when it writes the snapshot, but a flexible
        // eating window comes due on the clock — possibly with the app closed for
        // hours. Promote the CTA here (and refresh at that moment, below) so the
        // widget doesn't keep offering TAKE when the day's real next action is
        // opening the window. `windowOpensAt` is non-empty only while today's
        // window is still unopened, so this can't fire after it's been opened.
        if action == .take, let opens = dose.windowOpensAt, !opens.isEmpty, timeHasPassed(opens) {
            action = .openWindow
        }
        var logged = false
        if let marker = lastLoggedKeyValue() {
            logged = marker == "\(dose.date)_\(dose.slotId)"
        }
        return DoseEntry(date: Date(), dose: dose, action: action, justLogged: logged, isStale: dose.date != todayKeyString())
    }

    func placeholder(in context: Context) -> DoseEntry {
        DoseEntry(date: Date(), dose: sampleDose(), action: .take, justLogged: false, isStale: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (DoseEntry) -> Void) {
        completion(makeEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DoseEntry>) -> Void) {
        let entry = makeEntry()
        // Hourly fallback refresh. The app also nudges reloads via
        // WidgetCenter whenever the snapshot changes or a tap is reconciled.
        var refresh = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
        // Pull the next refresh forward to the moment the eating window comes due,
        // so the CTA changes on time instead of up to an hour late.
        if let opens = entry.dose?.windowOpensAt, !opens.isEmpty,
           let due = timeToday(opens), due > Date(), due < refresh {
            refresh = due
        }
        completion(Timeline(entries: [entry], policy: .after(refresh)))
    }
}

// MARK: - View

// Terminal Achromatic palette. WidgetKit can't load the app's JetBrains Mono
// bundle without embedding the font in this target (follow-up), so we
// approximate with the system monospaced design for now.
private let surface = Color(red: 0.051, green: 0.051, blue: 0.051) // #0D0D0D

struct OriginWidgetView: View {
    var entry: DoseEntry

    var body: some View {
        content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            wordmark
            if entry.isStale {
                staleState
            } else if let dose = entry.dose, !dose.allTakenToday {
                if entry.justLogged {
                    loggedState(dose)
                } else {
                    doseState(dose)
                }
            } else {
                emptyState
            }
        }
    }

    // Quiet brand mark, matching the lowercase Settings-footer treatment —
    // deliberately muted so it never competes with the dose content, which
    // stays the primary thing a glance at the widget should read.
    private var wordmark: some View {
        Text("origin")
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .tracking(0.5)
            .foregroundColor(.white.opacity(0.45))
    }

    // Eyebrow copy. For an ordinary dose the slot name IS the eyebrow (the time is
    // the headline). For the two day-state actions the eyebrow names the state, so
    // the label under it can carry the detail (which meds, when the window opens).
    private var eyebrow: String {
        switch entry.action {
        case .startDay: return "NOT STARTED"
        case .openWindow: return entry.dose?.timeLabel.isEmpty == false ? "WINDOW OPENS" : "EATING WINDOW"
        case .take: return (entry.dose?.slotLabel).map { $0.isEmpty ? "NEXT UP" : $0.uppercased() } ?? "NEXT UP"
        }
    }

    // Button copy tracks the action, so the widget never says "TAKE" when the tap
    // is going to start the day or open the eating window.
    private var ctaLabel: String {
        switch entry.action {
        case .startDay: return "START DAY"
        case .openWindow: return "OPEN WINDOW"
        case .take: return "TAKE"
        }
    }

    // Pending dose + the quick-log button.
    private func doseState(_ dose: NextDose) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // With a resolved time: state/slot name is the eyebrow, time is the
            // headline. Without one (schedule "none" / anchor not started): the
            // eyebrow stays, and the slot name becomes the headline.
            if dose.timeLabel.isEmpty {
                if entry.action != .take {
                    Text(eyebrow)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(.white.opacity(0.6))
                }
                Text(dose.slotLabel.isEmpty ? "NEXT UP" : dose.slotLabel.uppercased())
                    .font(.system(size: 16, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            } else {
                Text(eyebrow)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.6))
                Text(dose.timeLabel)
                    .font(.system(size: 22, weight: .bold, design: .monospaced))
                    .foregroundColor(.white)
            }
            ForEach(dose.items.prefix(2), id: \.self) { item in
                Text(item)
                    .font(.system(size: 13, weight: .regular, design: .monospaced))
                    .foregroundColor(.white.opacity(0.85))
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            takeButton
        }
    }

    // iOS 17+ interactive button. Below 17, widgets can't run App Intents, so
    // the widget stays a display-only surface (no button).
    @ViewBuilder
    private var takeButton: some View {
        if #available(iOS 17.0, *) {
            Button(intent: LogDoseIntent()) {
                Text(ctaLabel)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .overlay(Rectangle().stroke(Color.white, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    // Instant confirmation after a tap, before the app reconciles. Copy tracks the
    // action so "day started" isn't reported as "logged".
    private func loggedState(_ dose: NextDose) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(confirmEyebrow)
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundColor(.white.opacity(0.6))
            Text(confirmDetail(dose))
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
    }

    private var confirmEyebrow: String {
        switch entry.action {
        case .startDay: return "DAY STARTED ✓"
        case .openWindow: return "WINDOW OPEN ✓"
        case .take: return "LOGGED ✓"
        }
    }

    private func confirmDetail(_ dose: NextDose) -> String {
        switch entry.action {
        case .startDay: return dose.items.isEmpty ? "Anchor recorded" : dose.slotLabel
        case .openWindow: return "Eating window open"
        case .take: return dose.slotLabel.isEmpty ? "Dose taken" : dose.slotLabel
        }
    }

    // The snapshot is from a previous day (the app hasn't run since midnight).
    // Deliberately button-less: a tap would write into yesterday's day-row.
    private var staleState: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("NEW DAY")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundColor(.white.opacity(0.6))
            Text("Open origin to sync")
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ALL DONE")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundColor(.white.opacity(0.6))
            Text("Nothing left today")
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Widget

struct OriginWidget: Widget {
    let kind = "OriginWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            if #available(iOS 17.0, *) {
                OriginWidgetView(entry: entry)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 16)
                    .containerBackground(for: .widget) { surface }
            } else {
                OriginWidgetView(entry: entry)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 16)
                    .background(surface)
            }
        }
        .configurationDisplayName("Next Dose")
        .description("Your next supplement slot for today — tap to log it.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct OriginWidgetBundle: WidgetBundle {
    var body: some Widget {
        OriginWidget()
    }
}
