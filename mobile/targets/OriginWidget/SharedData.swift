import Foundation

// Shared contract between the RN app and the widget, via the App Group.
//   nextDose    (app → widget)  today's next dose snapshot.
//   pendingLogs (widget → app)  quick-log taps awaiting reconcile.
//   lastLogged  (widget → app)  "date_slot" the user just logged, for instant
//                               widget confirmation before the app reconciles.
// Keep these keys + shapes in sync with mobile/lib/widget.js.

let appGroupId = "group.app.origin-protocol"
let nextDoseKey = "nextDose"
let pendingLogsKey = "pendingLogs"
let lastLoggedKey = "lastLogged"

// What the widget's button does. Not always "log a dose": on an un-anchored day
// (or before a flexible eating window is opened) the primary action is the one the
// app's Hero offers, and it stamps the time the day's schedule cascades from.
enum DoseAction: String {
    case take                        // check the shown items off
    case startDay = "start_day"      // stamp today's anchor (+ log rx in medication mode)
    case openWindow = "open_window"  // stamp today's eating-window open time
}

struct NextDose: Codable {
    let slotLabel: String    // display name, e.g. "With Breakfast"
    let slotId: String       // stable slot id, e.g. "breakfast"
    let timeLabel: String    // e.g. "08:00" (empty when no resolved time)
    let items: [String]      // supplement names due at this slot
    let suppIds: [String]    // parallel ids — what a quick-log tap records
    let date: String         // "YYYY-MM-DD" this snapshot is for
    let allTakenToday: Bool  // true when nothing is left for today
    // Optional so a snapshot written by a pre-action build still decodes (it
    // would otherwise fail outright and the widget would fall back to sample data).
    let action: String?      // DoseAction raw value; absent → .take
    let windowOpensAt: String? // "HH:MM" while today's flexible window can still be opened
}

extension NextDose {
    var declaredAction: DoseAction { DoseAction(rawValue: action ?? "") ?? .take }
}

// One quick-log tap. Appended to the pendingLogs queue; the app reconciles it
// into that date's day-row and syncs to Supabase on next foreground.
struct PendingLog: Codable {
    let date: String
    let slot: String
    let suppIds: [String]
    let at: String           // "HH:MM" the tap happened
    // Optional for the same reason as NextDose.action: a queue written by the
    // previous widget build must still decode rather than being dropped.
    let kind: String?        // DoseAction raw value; absent → .take
}

func sharedDefaults() -> UserDefaults? {
    UserDefaults(suiteName: appGroupId)
}

func loadNextDose() -> NextDose? {
    guard let raw = sharedDefaults()?.string(forKey: nextDoseKey),
          let data = raw.data(using: .utf8) else { return nil }
    return try? JSONDecoder().decode(NextDose.self, from: data)
}

// Append a tap to the queue (read-modify-write the JSON string) and drop a
// confirmation marker for the slot just logged.
func appendPendingLog(_ log: PendingLog) {
    guard let defaults = sharedDefaults() else { return }
    var queue: [PendingLog] = []
    if let raw = defaults.string(forKey: pendingLogsKey),
       let data = raw.data(using: .utf8),
       let decoded = try? JSONDecoder().decode([PendingLog].self, from: data) {
        queue = decoded
    }
    queue.append(log)
    if let encoded = try? JSONEncoder().encode(queue),
       let str = String(data: encoded, encoding: .utf8) {
        defaults.set(str, forKey: pendingLogsKey)
    }
    defaults.set("\(log.date)_\(log.slot)", forKey: lastLoggedKey)
}

// The "date_slot" the user most recently logged from the widget, if any. The
// app clears this on reconcile.
func lastLoggedKeyValue() -> String? {
    sharedDefaults()?.string(forKey: lastLoggedKey)
}

// Local "YYYY-MM-DD", matching the app's dateKey(). The snapshot is stamped with
// the day it describes, so this is how the widget knows it has gone stale (the
// app writes snapshots only while it runs — after midnight the last one is a
// different day, and a tap on it would log into the WRONG day-row).
func todayKeyString() -> String {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    return f.string(from: Date())
}

// Has "HH:MM" (today, local) already passed?
func timeHasPassed(_ hhmm: String) -> Bool {
    let parts = hhmm.split(separator: ":")
    guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return false }
    guard let due = Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: Date()) else { return false }
    return Date() >= due
}

// "HH:MM" as a Date today, for scheduling the next timeline refresh.
func timeToday(_ hhmm: String) -> Date? {
    let parts = hhmm.split(separator: ":")
    guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return nil }
    return Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: Date())
}

// Rendered when the App Group is empty (fresh install, or before the app has
// written a snapshot). Also used for the widget gallery placeholder. Stamped with
// today so the gallery preview never renders as a stale day.
func sampleDose() -> NextDose {
    NextDose(
        slotLabel: "With Breakfast",
        slotId: "breakfast",
        timeLabel: "08:00",
        items: ["Vitamin D3", "Omega-3", "Magnesium"],
        suppIds: ["sample-1", "sample-2", "sample-3"],
        date: todayKeyString(),
        allTakenToday: false,
        action: DoseAction.take.rawValue,
        windowOpensAt: nil
    )
}
