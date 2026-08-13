# Origin — App Store Listing (v1.0.0)

Copy-paste-ready App Store Connect metadata + a screenshot plan + the launch
checklist. Positioning: the **design-led** supplement & medication tracker for
people who run a real protocol (thyroid, hormones, optimizers) — the wedge vs.
the cluttered incumbents is (1) how it looks, (2) that it tracks **how you feel**,
not just what you take, and (3) timing guidance + shareable protocols.

**Category:** Health & Fitness (primary). **Age rating:** 12+ (health/medical references).
**Devices:** iPhone only (iPad support was dropped Aug 12 — the layout is phone-designed).

> **Launching FREE.** `mobile/lib/pro.js MONETIZATION_ENABLED = false` unlocks every
> feature; the paywall code is preserved but dormant. **Nothing in this listing may
> mention Pro, subscriptions, trials, or prices** — metadata that describes features
> or pricing the binary doesn't have is a Guideline 2.3.1 rejection. Declare **no**
> in-app purchases in App Store Connect. When Sofia decides to charge, the RevenueCat
> checklist lives in the Phase 4 section of `ORIGIN-HANDOFF.md`, and this file gets
> the Pro copy back at the same time as the products go live.

---

## App name  (30 char max)
**Recommended:** `Origin: Supplement Tracker`  *(26)*
Alternates: `Origin — Supplements & Meds` (27) · `Origin: Protocol Tracker` (24)

## Subtitle  (30 char max)
**Recommended:** `Supplements & how you feel`  *(26)*
Alternates: `Your protocol, beautifully run` (30) · `Track meds, supplements, mood` (29)

## Keywords  (100 char max · comma-separated · NO spaces · don't repeat name/subtitle words)
```
medication,reminder,vitamin,pill,dose,protocol,thyroid,routine,intake,stack,regimen,med,schedule
```
*(Apple indexes the name + subtitle separately, so those words are omitted here to
avoid waste. Swap in `levothyroxine`, `nootropic`, or `adherence` to test.)*

## Promotional text  (170 char max · editable anytime without review)
```
The supplement tracker that finally looks as considered as your protocol. Track what you take, log how you feel, and see what's actually working. Free.
```

## Description  (4000 char max)
```
Origin is a supplement and medication tracker for people who take their protocol seriously — and want a tool that looks the part.

Most trackers are cluttered checklists. Origin is a calm, considered daily view: what to take, when, and whether it's working. Built for thyroid patients, people on hormones, and anyone running a real regimen.

YOUR DAILY PROTOCOL
• Supplements, medications, doses, and schedules in one place
• A clean daily checklist with reminders that arrive at the right time
• Cascade timing — set your anchor (your first medication, or when you wake) and the rest of the day flows from it
• Intermittent fasting, fixed clock times, and pinned reminders for the doses that can't move
• A home-screen widget showing your next dose, with one-tap logging

HOW YOU FEEL, NOT JUST WHAT YOU TOOK
• A one-tap daily check-in — seconds, not a form
• Adherence and outcome trends over time, so you can see what's actually working
• Apple Health, optional and read-only: sleep, HRV, and resting heart rate shown alongside your protocol

BUILT TO SHARE
• Timing guidance — know what to space apart (for example, levothyroxine and calcium)
• Protocol PDF — hand your doctor something clean and readable
• Send a protocol to another Origin user

Origin is free. Every feature above is included.

Origin is a personal wellness tool, not a medical device, and does not provide medical advice. It does not diagnose, treat, or prevent any condition. Always consult your doctor or pharmacist before changing what you take.

Terms: https://origin-protocol.vercel.app/terms.html
Privacy: https://origin-protocol.vercel.app/privacy.html
```

## What's New  (for v1.0.0)
```
Welcome to Origin. Build your protocol, track how you feel, and see what's working — beautifully.
```

---

## Screenshots  (iPhone 6.9" · 1320×2868 · up to 10 · captions above each frame)

Apple now takes the **largest size per device family** and scales it down, so the
6.9" set is the only one required (1290×2796 from a 6.7" device is still accepted).
**No iPad set needed** now that the app ships iPhone-only.

Shoot from the **App Review account** (clean, generic demo protocol — NO real
medical data, per the design-system rule). Suggested sequence (first 3 matter
most — they're what shows in search):

1. **Home / today** — caption: *"Your protocol, beautifully organized."*
2. **Insights · adherence** — *"See what you actually take."*
3. **Daily check-in** — *"Track how you feel, not just what you take."*
4. **Insights · recovery trend** — *"Watch it work over time."*
5. **Timing guidance** — *"Know what to space apart."*
6. **Protocol PDF** — *"Hand your doctor a clean protocol."*
7. *(optional)* **Home-screen widget** — *"Your next dose, one tap away."*

Frame in your device mockup + the Terminal-Achromatic palette (canvas #0D0D0D,
white/green accents). Keep captions in Space Grotesk to match the brand.

---

## Launch checklist

**In the binary — DONE (Aug 12):** iPhone-only device family · privacy manifest
declares analytics · unused HealthKit write permission removed · Terms linked in
Settings · widget/app version auto-sync (`npm run sync:widget-version`, also wired
to `eas-build-post-install`).

**Before submission:**
- [ ] **Deploy the web app** so the updated `/privacy.html` (now covers Apple Health
      + in-app account deletion) and `/terms.html` are live. Apple checks the
      privacy URL, and a HealthKit app without a Health disclosure gets rejected.
- [ ] **Cut the submission build** (EAS cloud quota reset Aug 1, so no local build
      needed). It carries the action-aware widget, which has NOT been on a device yet
      — verify start-day / open-window taps from the home screen before submitting.
- [ ] **App privacy "nutrition labels"** in ASC — must match `PrivacyInfo.xcprivacy`:
      Email, Name, User ID, **Health data** → App Functionality; **Product Interaction**
      → Analytics. Not used for tracking; no advertising identifiers.
- [ ] **Declare no in-app purchases.** Free app, no subscription products.
- [ ] Age rating 12+ · **Support URL** (required field — needs a real page or a
      mailto-backed one) · marketing URL optional.
- [ ] **Demo account** for App Review: `appreview@abismo.design`, seeded with a
      generic protocol. Confirm it exists and signs in on the submitted build.
- [ ] **Review notes** — the three things a reviewer can't discover alone:
      (1) sign-in is required because a protocol syncs across devices and the
      reminder queue is server-side; (2) Apple Health is optional and read-only
      (sleep / HRV / resting HR) and the app is fully usable without granting it;
      (3) the home-screen widget's one-tap logging needs iOS 17+.
- [ ] Paste the metadata above; upload the 6.9" screenshots.

**Soft launch (after approval):**
- [ ] Release to a small cohort (phased release or TestFlight external) rather than
      straight to full public.
- [ ] Watch the funnel in PostHog: install → onboarding complete → first item added →
      D7 / D30 retention. With no paywall, **retention is the only signal that matters** —
      monetization questions come later, off real numbers.

**Explicitly NOT now (post-launch):** subscriptions/RevenueCat, barcode scan, Android,
scaled product DB, referrals.
