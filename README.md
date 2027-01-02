# Dozy

A pill tracker for iPhone, as a native SwiftUI app and as an installable website. Press and hold today's pill to pop it out of the blister pack.

**[Try it with example history](https://anac-borba.github.io/Dozy/?sample)** · **[Open Dozy](https://anac-borba.github.io/Dozy/)**

> **Design by [Aditya Raotole](https://x.com/RaotoleAditya)**, rebuilt here with his permission. This is a personal project: it is not for sale and not on the App Store.

![Today before and after taking the pill, History and Refills](.github/screens.webp)

- **Today:** a two-week foil pack where only today's pill can be popped, with sound, haptics and a confirmed undo
- **History:** a monthly calendar with the time of each dose, plus current and longest streaks. A dose you took but forgot to mark can be added later
- **Refills:** pills left, the day they run out, lot, expiry and an optional warning
- **You:** light and dark appearance, a discreet daily reminder, CSV export and full data deletion
- **Widget:** today's pill or the whole week on the Home Screen, and a circle for the Lock Screen. It never shows the medication name. "Took it" marks today's dose without opening the app and cancels the reminder; tapping anywhere else opens it

Your pills and history are stored only on the device. If the web version breaks, it sends the technical error to my [error monitor](https://github.com/anac-borba/monitor-de-erros): the error type, the message without quoted text and the code location. VoiceOver and Reduce Motion are supported.

## Web version

`docs/` holds the [web version](https://anac-borba.github.io/Dozy/), which installs from Safari with Add to Home Screen and works offline. It is plain HTML, CSS and JavaScript, with no accounts, ads or analytics. Its only outside connection is the error report described above. Add `?sample` to the address to see example history.

It has no reminders, haptics or widget, which need the native app.

Run its tests with `cd web-tests && npm install && npm test`. They cover saving, undo, forgotten days, two open tabs, day changes, backups, appearance and accessibility.

## Running the native app

Requires Xcode 16 or later and iOS 17 or later. Open `Dozy.xcodeproj` and run. Launch with `--sample` to see example history.

The widget reads today's dose through the App Group `group.com.anacborba.dozy`. To run on a real iPhone, choose your own team and App Group in Signing & Capabilities, for both the Dozy and DozyWidget targets. If you change the App Group, change `Storage.group` in `Shared/Dose.swift` to match.

Then open Dozy once, touch and hold the Home Screen, tap Edit, Add Widget, and search for Dozy. The website can't add a widget, because iOS only allows that for native apps.

## Credits

The original Dozy design and interaction are by [Aditya Raotole](https://x.com/RaotoleAditya). The code, textures and sounds were made from scratch for this project, as were the History, Refills and You screens.

Typeface: Atkinson Hyperlegible Next, by the Braille Institute, under the SIL Open Font License.

The medication shown is fictional. Dozy is not medical advice.
