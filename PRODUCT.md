# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

**Primary:** people who are in meetings all day. They want to mute without using the meeting app's own mute control, or to mute instantly without switching back to the meeting window. While muted, they want to be sure the mic really is off.

No secondary audience is confirmed.

## Product Purpose

Mewt Mic is a menu-bar utility that mutes the microphone system-wide from anywhere on the Mac, and shows the mic's state through a cat.

It succeeds when a user can mute without leaving what they are doing, then glance at the cat and stop worrying about whether the mic is open.

## Positioning

One control and one indicator for the microphone itself, independent of any meeting app. Mewt mutes connected input devices through CoreAudio, so the same action and the same cat apply whichever app the call is in.

## Operating Context

- Used alongside meeting apps, usually while another window has focus. The user is often presenting, taking notes or working in something else.
- Checked in quick glances, many times a day, more often than it is opened.
- Full-screen meetings and screen sharing can hide the menu bar, which is currently the only place the state is shown.
- Microphones change mid-day: built-in, USB, AirPods and other Bluetooth devices.

## Capabilities and Constraints

**Shipping in 1.0**

- Toggle mute: popover button, right-click on the menu-bar icon, or global hotkey (default ⌥M).
- Push-to-talk: hold a global hotkey (default ⌥Space). The keystroke still reaches the focused app.
- Four states: Unmuted, Talking, Push-to-Talk, Muted. All surfaces derive from the same `MicStatus`.
- Live input level in the popover.
- Customizable hotkeys, first-run welcome with a contextual mic-permission request, bug reporting by email or GitHub.
- Free. Optional one-time tips (Treat, Tuna Can, Cat Tower) unlock nothing.

**Constraints**

- **This is a macOS app only.** `Platform` says `ios` because the schema has no macOS value and that is its closest Apple-native option. Follow macOS conventions (menu bar, pointer, keyboard); ignore touch and iPhone layout guidance.
- Requires macOS Tahoe 26.4 or later.
- Native SwiftUI/AppKit app with no Dock icon or main window; the popover is the main UI.
- No network calls, analytics, crash reporter or account, permanently. Audio is never recorded, stored or transmitted. StoreKit purchases are handled by the OS.
- Mewt cannot detect speech while muted; macOS silences its input too. Do not design a "you're talking while muted" feature.
- Mute is confirmed per device by reading CoreAudio back. A mic that claims to be muted but still sends audio cannot be detected.
- Some devices may not support mute, and there may be no mic or no mic permission. These states need honest UI.
- App Store copy says "tip" or "support", never "donate". Apple product names stay out of the app name and subtitle.
- UI is English only.

**Decided, not yet built**

- Mic state must stay visible even when the menu bar is hidden, such as in full screen. Any indicator beyond the menu bar must be possible to turn off. (Decided 2026-12-22.)
- That indicator is a floating cat only, not the whole popover. It is off by default. (Decided 2026-12-22.)

**Open**

- Paid character packs (Plus, Studio) are deferred, with no committed scope, price or date.

## Brand Commitments

- App Store name: **Mewt Mic**. In-app name: **Mewt** (mute + meow).
- The cat is the mic indicator. Being cute is part of the product's job, together with being clear.
- Current mascot: a cat for open states and a paw print for muted.

## Evidence on Hand

- Logo: `assets/icon.png`, 1024×1024, exported from `Mewt/AppIcon.icon`. After changing the icon, export it again:
  `"/Applications/Xcode.app/Contents/Applications/Icon Composer.app/Contents/Executables/ictool" Mewt/AppIcon.icon --export-image --output-file assets/icon.png --platform macOS --rendition Default --width 1024 --height 1024 --scale 1`
- App Store screenshots: `assets/screenshots/`
- Listing copy: `tasks/app-store-listing.md`
- Mascot assets: `Mewt/Assets.xcassets/`
- No testimonials, reviews, press or usage numbers exist. Do not invent them.

## Product Principles

1. **Never leave the mic state in doubt.** If muting fails or cannot be confirmed, say so. A reassuring cat that is wrong is the worst failure.
2. **Stay out of the meeting.** Muting never requires switching windows or stealing focus.
3. **Readable at a glance.** The state is clear without opening anything or reading text.
4. **Cute carries the signal.** Personality makes the state easier to read and never competes with it.
5. **Present, but dismissible.** The state is always available, and the user controls how much screen it takes.

## Accessibility & Inclusion

No formal standard is set. Existing behavior to preserve: VoiceOver labels for mic state and Reduce Motion support in the popover mascot. The menu-bar animation does not currently check Reduce Motion.
