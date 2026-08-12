// Home-screen widget bridge.
//
// The widget process (targets/OriginWidget) is sandboxed from this app — they
// share data ONLY through the `group.app.origin-protocol` App Group container:
//
//   nextDose    (app → widget)  JSON snapshot of today's next dose + the action
//                               its button performs (see ACTIONS below).
//   pendingLogs (widget → app)  JSON queue of taps awaiting reconcile. Each entry
//                               carries its `kind` so the app applies the right
//                               side effect, not just the checkmarks.
//   lastLogged  (widget → app)  marker so the widget can confirm a tap instantly.
//
// In JS-only contexts (web, Expo Go) the native ExtensionStorage module is
// absent and every call no-ops, so this is safe to call anywhere.

import { ExtensionStorage } from '@bacons/apple-targets';
import { fmtTime, parseHHMM } from 'shared/lib/time';

const APP_GROUP = 'group.app.origin-protocol';
const WIDGET_NAME = 'OriginWidget';
const NEXT_DOSE_KEY = 'nextDose';
const PENDING_LOGS_KEY = 'pendingLogs';
const LAST_LOGGED_KEY = 'lastLogged';

const storage = new ExtensionStorage(APP_GROUP);

// What a widget tap MEANS. The widget's one button is not always "log a dose" —
// on a day that hasn't been anchored yet, or before a flexible eating window has
// been opened, the primary action is the same one the Hero offers in-app (start
// my day / start eating window), and it carries a side effect beyond ticking
// items off: it stamps the time the rest of the day's schedule cascades from.
//   take        → check the shown items off (the ordinary case)
//   start_day   → stamp today's anchor (pill_time), + check rx items in
//                 medication mode — mirrors Today.js's startDay()
//   open_window → stamp today's eating_window_open — mirrors openEatingWindow()
export const ACTIONS = { take: 'take', startDay: 'start_day', openWindow: 'open_window' };

// Pick what the widget should show + offer. Rules, in order:
//  1. Anchor mode (medication/wakeup) with no anchor recorded → START DAY. This
//     preempts everything because without an anchor NOTHING downstream resolves
//     to a time — same reason the Hero shows only "start my day" in this state.
//  2. Flexible IF, window neither opened nor closed, and its planned open time
//     has arrived → OPEN WINDOW. Before that time, pending fasted items still
//     show normally, so the widget never hides a due dose all morning.
//  3. Earliest UPCOMING slot (time > now) that still has an unchecked item.
//  4. Else the earliest already-passed slot with an unchecked item, so a missed-
//     but-pending dose is still surfaced rather than claiming the day is done.
//  5. Else, if items are pending but none resolve to a time (schedule "none"),
//     show them without a time.
//  6. Else nothing is pending: offer the window if it's still unopened, else
//     allTakenToday.
//
// Mirrors the app's own nextFixedSlot logic (Today.js) but spans every schedule
// mode and accounts for checked state. `todayKey` stamps the payload so a quick-
// log tap reconciles into the correct day-row even if the app opens later.
export function buildNextDose({ slotDefs, ctx, getSuppsForSlot, isChecked, getSlotTime, todayKey, eatingWindowClose = null, now = new Date() }) {
  const { scheduleMode, scheduleConfig: cfg, effectivePillTime, eatingWindowOpens, dk } = ctx;
  const isAnchorMode = scheduleMode === 'medication' || scheduleMode === 'wakeup';
  const isFlexibleIF = scheduleMode === 'fasting' && !!cfg?.eating_window_flexible;
  const eatingWindowOpen = eatingWindowOpens?.[dk] || null;
  const canOpenWindow = isFlexibleIF && !eatingWindowOpen && !eatingWindowClose;
  // Non-empty only while today's window can still be opened. The widget reads it
  // to promote its own CTA when the planned time passes with the app closed.
  const windowOpensAt = canOpenWindow ? cfg?.eating_window_start || '' : '';
  const base = { date: todayKey, allTakenToday: false, windowOpensAt };

  const openWindowPayload = () => ({
    ...base,
    action: ACTIONS.openWindow,
    slotLabel: 'Eating window',
    slotId: 'eating_window', // pseudo-slot: nothing is checked off, only the window stamped
    timeLabel: windowOpensAt,
    items: [],
    suppIds: [],
  });

  if (isAnchorMode && !effectivePillTime) {
    // Medication mode logs the anchor dose along with starting the day (as
    // startDay() does); wakeup mode only records the wake time, nothing to log.
    const rx = scheduleMode === 'medication' ? getSuppsForSlot('rx').filter((s) => !isChecked('rx', s.id)) : [];
    return {
      ...base,
      action: ACTIONS.startDay,
      slotLabel: rx.length ? slotDefs.find((s) => s.id === 'rx')?.label || 'Anchor Medication' : 'Start your day',
      slotId: 'rx',
      timeLabel: '',
      items: rx.map((s) => s.name),
      suppIds: rx.map((s) => s.id),
    };
  }
  if (canOpenWindow && windowOpensAt && now >= parseHHMM(windowOpensAt)) return openWindowPayload();

  let upcoming = null; // { t, ...entry }
  let overdue = null;  // { t, ...entry }
  let timeless = null; // entry — pending but no resolvable time
  let anyPending = false;

  for (const sd of slotDefs) {
    const supps = getSuppsForSlot(sd.id);
    if (supps.length === 0) continue;
    const pending = supps.filter((s) => !isChecked(sd.id, s.id));
    if (pending.length === 0) continue;
    anyPending = true;
    const entry = {
      label: sd.label,
      slotId: sd.id,
      items: pending.map((s) => s.name),
      suppIds: pending.map((s) => s.id),
    };
    const t = getSlotTime(sd.id, ctx);
    if (!t) {
      if (!timeless) timeless = entry;
      continue;
    }
    entry.t = t;
    if (t > now) {
      if (!upcoming || t < upcoming.t) upcoming = entry;
    } else if (!overdue || t < overdue.t) {
      overdue = entry;
    }
  }

  const pick = upcoming || overdue;
  if (pick) {
    return { ...base, action: ACTIONS.take, slotLabel: pick.label, slotId: pick.slotId, timeLabel: fmtTime(pick.t), items: pick.items, suppIds: pick.suppIds };
  }
  if (timeless) {
    return { ...base, action: ACTIONS.take, slotLabel: timeless.label, slotId: timeless.slotId, timeLabel: '', items: timeless.items, suppIds: timeless.suppIds };
  }
  // Nothing pending — but an unopened window is still an action worth offering.
  if (canOpenWindow) return openWindowPayload();
  return { ...base, action: ACTIONS.take, slotLabel: '', slotId: '', timeLabel: '', items: [], suppIds: [], allTakenToday: !anyPending };
}

// Serialize + push to the App Group, then reload the widget. Guarded so a
// missing native module (web/Expo Go) or a write failure never breaks the app.
export function writeNextDose(payload) {
  try {
    storage.set(NEXT_DOSE_KEY, JSON.stringify(payload));
    ExtensionStorage.reloadWidget(WIDGET_NAME);
  } catch {
    // no-op
  }
}

// Drain the quick-log queue the widget's LogDoseIntent has been appending to.
// Returns an array of { date, slot, suppIds, at, kind } (empty on any failure).
// `kind` is absent on entries queued by pre-action widget builds — treat as 'take'.
export function readPendingLogs() {
  try {
    const raw = storage.get(PENDING_LOGS_KEY);
    const parsed = raw ? JSON.parse(raw) : [];
    return Array.isArray(parsed) ? parsed : [];
  } catch {
    return [];
  }
}

// Clear the queue + the confirmation marker after a successful reconcile, then
// reload so the widget drops its "✓ Logged" state and shows the fresh snapshot.
export function clearPendingLogs() {
  try {
    storage.remove(PENDING_LOGS_KEY);
    storage.remove(LAST_LOGGED_KEY);
    ExtensionStorage.reloadWidget(WIDGET_NAME);
  } catch {
    // no-op
  }
}
