# Mewt Mic — App Store Connect Listing

Copy-paste ready for submission. Fields below match App Store Connect's "App Information" and "Version Information" sections.

---

## App Name (30 chars max)

```
Mewt Mic
```

(8 / 30)

---

## Subtitle (30 chars max)

```
Menu-bar mic mute & indicator
```

(29 / 30)

> v1.0 was rejected under 5.2.5 for "Menu-bar mic mute for macOS": Apple
> flags Apple product names (macOS, Mac) in the subtitle. Keep them out of
> name/subtitle; "macOS Tahoe 26.4 or later" in the description is fine.

---

## Primary Category

`Utilities`

## Secondary Category

`Productivity`

> Note: `MARKETING.md` listed Entertainment as secondary, but **Productivity**
> aligns better with the actual use case (meetings, work). Reviewer may flag
> Entertainment as off-brand for a mic utility. Recommend Productivity.

---

## Keywords (100 chars max, comma-separated, NO spaces after commas)

```
mute,microphone,meeting,menu bar,push to talk,hotkey,mic indicator,toggle,privacy
```

(81 / 100)

**Notes**:

- "Mic" is already in app name — Apple search matches it without spending a keyword.
- Avoided naming competitor apps (Zoom/Meet/Discord) — Apple has rejected listings for that.
- "mute" + "microphone" covers the dominant search intent.

---

## Promotional Text (170 chars max — can be updated WITHOUT resubmission)

```
A privacy-first menu-bar mic mute. One hotkey, system-wide silence. No account, no cloud, no audio ever leaves your Mac.
```

(124 / 170)

> Use this field for launch announcements, sales, or feature flags later
> without filing a new build.

---

## Description (4000 chars max)

```
Mewt Mic is a privacy-first menu-bar mic mute. Toggle your microphone system-wide with a hotkey or one click — no accounts, no cloud, no audio ever leaves your Mac.

WHY MEWT?

A mic indicator you can trust. A cat in your menu bar shows whether your mic is on, picking you up, or muted. Open it and the cat fills with green as you talk, so one look tells you your mic is live.

ONE-TAP CONTROL

• Left-click the menu-bar icon to see your mic and mute or unmute it.
• Right-click to toggle mute instantly without opening anything.
• Global hotkey: ⌥M to toggle, or hold ⌥Space for push-to-talk.
• Change either hotkey to whatever fits your fingers.

KEEP THE CAT ON YOUR SCREEN

Menu bar hidden? Drag the cat out of the popover, or click the pin, and it stays on top of your other windows. Click it to mute or unmute. It is off until you want it.

SYSTEM-WIDE MUTE

When you mute in Mewt, you are muted everywhere. Mewt uses CoreAudio to mute every connected microphone at the operating-system level, then checks that each one responded. If one didn't, Mewt names it and says "Not fully muted" instead of telling you all is well.

PRIVACY YOU CAN VERIFY

Mewt does nothing it does not need to. There is no account, no sign-in, no analytics, no crash reporting, and no network activity of any kind. Audio is processed in memory only — never recorded, written to disk, or transmitted. The privacy manifest declares zero data collection.

DESIGNED FOR MEETING-HEAVY WORK

• Push-to-talk for the occasional ad-hoc moment when you usually stay muted.
• Quiet menu-bar accessory: no Dock icon, no nagging notifications.
• Light on memory and battery.
• Works fully offline.

REQUIREMENTS

macOS Tahoe 26.4 or later.

Privacy policy: https://mewt.nin-070.workers.dev/privacy.html
Support: https://mewt.nin-070.workers.dev/
```

(~1814 / 4000)

**Rules followed**:

- No mention of paid tiers (Plus / Studio) — every feature is free.
- No mention of "talk-while-muted detection" — feature retired.
- Hook (first ~170 chars) stands alone as the snippet.
- All-caps section headers render bold in App Store typography.

---

## What's New in This Version (release notes)

```
A new look, and a mute you can check.

• New popover: the cat is now the level meter. It fills with green as you talk and turns into a paw when you're muted.
• Keep the cat on your screen: drag it out of the popover, or click the pin. Click the cat to mute.
• Mewt now checks that every microphone really muted, and tells you which one didn't.
• Fixed "No microphone" showing after you connect AirPods while Mewt is running.
• Simpler Settings and Support pages. Quit is now in Settings.
```

---

## Privacy Practices (App Privacy section)

| Question               | Answer                                          |
| ---------------------- | ----------------------------------------------- |
| Data used to track you | **None**                                        |
| Data linked to you     | **None**                                        |
| Data not linked to you | **None**                                        |
| Privacy policy URL     | `https://mewt.nin-070.workers.dev/privacy.html` |

Declare: **Data Not Collected**.

---

## Support / Marketing URLs

| Field                | Value                                                       |
| -------------------- | ----------------------------------------------------------- |
| Support URL          | `https://mewt.nin-070.workers.dev/`                         |
| Privacy Policy URL   | `https://mewt.nin-070.workers.dev/privacy.html`             |
| Marketing URL (opt.) | leave blank — same as Support URL until landing page exists |

---

## Age Rating

`4+` (no objectionable content)

---

## Pricing & Availability

- **Price tier**: Free
- **Availability**: All territories
- **In-App Purchases**: 3 consumable tips (Treat / Tuna Can / Cat Tower) — see `tasks/pre-submission.md` §8. Never call them "donations"
- **Game Center**: Off
