import AppIntents
import WidgetKit
import Foundation

// Quick-log: fired by the widget's button (iOS 17+). Runs in the widget extension
// process, so it can't touch the RN app or Supabase directly. Instead it appends
// the currently-shown dose to the App Group pendingLogs queue (see
// SharedData.appendPendingLog) — the app drains that queue and syncs to the
// server on its next foreground (deferred reconcile). Reloading the timeline
// makes the widget immediately show its confirmation state.
//
// The tap is not always "log these items": the queued entry carries the snapshot's
// `kind`, so a start-day / open-window tap also stamps the day's anchor or window
// time on reconcile. Without that, checking items off leaves the day un-anchored
// and every downstream slot time unresolved.
@available(iOS 16.0, *)
struct LogDoseIntent: AppIntent {
    static var title: LocalizedStringResource = "Log dose"
    static var description = IntentDescription("Log your next dose, start your day, or open your eating window.")

    func perform() async throws -> some IntentResult {
        guard let dose = loadNextDose(), !dose.allTakenToday else { return .result() }
        let action = dose.declaredAction
        // A stale snapshot (written before midnight) would log into the wrong day.
        guard dose.date == todayKeyString() else { return .result() }
        // Only a plain log needs items; the day-state actions stand on their own
        // (wakeup mode records the anchor without logging anything).
        guard action != .take || !dose.suppIds.isEmpty else { return .result() }
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let at = formatter.string(from: Date())
        appendPendingLog(PendingLog(date: dose.date, slot: dose.slotId, suppIds: dose.suppIds, at: at, kind: action.rawValue))
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
