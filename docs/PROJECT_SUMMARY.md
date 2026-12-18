# DailyHadith: project summary

The current state, decisions and plan, so a new session can continue without the earlier conversation. Last updated 2026-12-10.

## 1. What the app is

A macOS app that sends a random authentic hadith as a notification at set times each day. Every hadith sent is kept in a list inside the app. Each hadith shows the **Arabic original**, a **translation** (Bangla by default for this user), the **reference number** and a **source link**.

- Repo: https://github.com/nayanchamp7/dailyhadith (branch `main`, remote over SSH: `git@github.com:nayanchamp7/dailyhadith.git`)
- Local folder: `/Users/webappick/Local Sites/dailyhadith`
- Bundle ID: `com.dailyhadith.app`. Minimum macOS 13.

## 2. Owner's requirements (as asked)

1. Notify a random hadith **2 times a day** by default, at **12:00 PM and 5:00 PM**. The owner first wrote "12am"; we chose 12:00 PM (noon), and it can be changed in Settings.
2. A list in the app of every hadith already notified, viewable any time.
3. Hadiths chosen for **popularity, trust, validity and references**: they must be authentic, with Islamic references.
4. Show the **Arabic** and the user's **native language** (Bangla), with **reference numbers and a source link**.
5. In Settings: **how many times a day** (default 2), a **time picker for each slot**, and the **translation language** from a dropdown (default: Bangla; "System default" is still an option).
6. Only these pages: **Hadiths** (the list), **Settings**, and **Enable Notifications** (instructions to turn notifications on).
7. **Date filter (2026-12-14):** a sticky bar between the Hadiths header and the list filters by day; today is selected by default and on every launch (`AppModel.filterDay`, nil = today, not saved). Previous/next day arrows, a large date button ("Monday, December 14, 2026") that opens a custom month calendar in a popover (`CalendarPopover`, drawn by the app at full resolution, no scaling: Cochin month title, gold month arrows, green filled selected day, gold ring on today, gold dot on days with hadiths, future days greyed and not clickable; picking a day closes it; the owner rejected the stretched system calendar on 2026-12-14), Today (⌘T) and a count. Snapshot switch for the calendar: `DAILYHADITH_CALENDAR=1`. Clicking a notification switches to that hadith's day. A day with no hadiths shows "No hadith on this day", plus "Next hadith arrives today at …" when the day is today and one is still due (text approved by the owner). Snapshot switch: `DAILYHADITH_DAYS_AGO=N`.
8. **Topics (2026-12-15):** Settings › Topics is a multi-select grid of 16 topics (owner chose 16 over 8 broad topics or all 78 books). The API (fawazahmed0/hadith-api) has no tags or subjects, only Bukhari's 97 books (`metadata.sections`, `section_details`), and grades are empty for Bukhari. `Topic` in `Hadith.swift` maps whole book numbers to topics (every book exactly once; table in README). Saved as `topics` (string array) in UserDefaults; all by default; the last selected chip cannot be turned off. Scheduling picks only from chosen topics; a topic change clears upcoming slots and re-picks; an exhausted pool restarts for those topics only and avoids the most recent picks. Tested in the real app: Du'a only gave 30 slots all from book 80; Fasting+Hajj gave only books 25–32; all topics spread over 20 books.
9. **Data fix:** hadith 2615 has book 0 in the source; its number lies in book 51 (Gifts) per `section_details`, so the dataset and `build_dataset.py` now fill the book from the number ranges (number inside the book unknown, 0).
10. **Bangla interface (2026-12-15):** every app string is Bangla by default; Settings › General › App language switches to English (`AppModel.uiLanguage`, saved as `uiLanguage`, default `bn`). Strings are inline pairs `tr("বাংলা", "English")` (`Strings.swift`); `Words` writes Bangla digits, dates (Bangla month and weekday names) and times with the time of day (ভোর, সকাল, দুপুর, বিকাল, সন্ধ্যা, রাত). Headings use Kohinoor Bangla in Bangla mode (`Fonts.heading`), Cochin in English; the logo always uses Cochin. Menu bar menu and DailyHadith › সেটিংস… follow the language. Kept in English on purpose: the DailyHadith logo and name, the notification title, Bukhari book names (the source, including the Bangla edition, only has English book names), macOS's own button names quoted in the steps (Allow, Persistent, Alerts, Allow notifications), sunnah.com links. Not translatable here: the time pickers in Settings (macOS draws them in the Mac's language). The sidebar uses the short label "নোটিফিকেশন"; its page title is "নোটিফিকেশন চালু করুন".
11. **Unselect all (2026-12-15):** Settings › বিষয় has "সব নির্বাচন করুন · সব বাতিল করুন" (Select all · Unselect all); the one that can't act is dimmed. The ticked set (`topics`) may now be empty, and the last chip is no longer locked. The schedule and the saved "topics" key use `activeTopics`, the last non-empty set, so an empty moment changes nothing; the next tick replaces it. No message is shown while none are ticked (none was requested). Checked with `DAILYHADITH_TOPICS` steps separated by "|", e.g. "dua||fasting".
12. **About page (2026-12-15):** sidebar item পরিচিতি / About (⌘5, was ⌘4 until Books, `Page.about`, `AboutView.swift`). Card 1: app icon, name, version (from `CFBundleShortVersionString`, set by `VERSION` in `scripts/build_app.sh`, Bangla digits in Bangla mode), a short description and the source. Card 2 "নির্মাতার পক্ষ থেকে" / "From the maker": the owner's dua request, in the app's language. Not added to the menu-bar menu or the standard app-menu "About DailyHadith" (not asked). Snapshot option `DAILYHADITH_UI=en` renders in English.
13. **Copy as image (2026-12-15):** each hadith card's footer has "ছবি কপি" / "Copy image" (the text-only কপি / Copy button was removed on request; text can still be selected and copied with ⌘C). `ShareImage.swift` draws `HadithShareImage` (760 pt wide, rendered at 2x, light colours forced) and puts PNG and TIFF on the clipboard; the button shows "ছবি কপি হয়েছে" for 1.5 s. Snapshot options: `DAILYHADITH_SHARE=<n>` writes share-<n>.png, plus `DAILYHADITH_SHARE_COPY=1` to copy it.
7. App name **DailyHadith**.
8. Look: **green and gold**, an Islamic feel; the header styled after the **Kaaba kiswa** (black cloth with gold Arabic calligraphy); the **sidebar in the same theme as the header**, with the star pattern in both; clean, attractive and accessible UI with polished UX.

14. **Subject books (2026-12-18):** sidebar item বই / Books (⌘2, `Page.books`, `BooksView.swift`, `Books.swift`). The owner asked for a reminder to read hadithbd.com subject books: pick a subject, get one daily notification with the next unread book (name and link), read it in the default browser, mark it read in the app, and the next reminder brings the next book; user sets the time and can switch it on and off. Data: hadithbd.com has no API and sits behind Cloudflare, so the list (21 subjects, 194 books, site order, read 2026-12-18) was copied by hand into `data/hadithbd-books.tsv`; `scripts/build_books.py` writes `Resources/books.json`, which `build_app.sh` bundles. Link = `https://www.hadithbd.com/books/<slug>/`. Settings in UserDefaults: `bookCategory` (default 1, আকিদা), `bookReminderOn` (default off), `bookReminderTime` (default 21:00), `readBooks` (slug → date). The reminder is one repeating `UNCalendarNotificationTrigger` with id `book-reminder` (the hadith sync only touches `dh-` ids), category `book` with a "বইটি পড়ুন" action that opens the book; replaced whenever the subject, time, read set or app language changes, removed when off or when every book of the subject is read. English subject names are the app's own translations (`BookCategory.english`); book titles stay Bangla. Snapshot options: `DAILYHADITH_BOOKCAT=<id>`, `DAILYHADITH_READ=<n>` (first n books read), `DAILYHADITH_BOOKS_ON=1`. Sidebar shortcuts now follow sidebar order (⌘1 Hadiths, ⌘2 Books, ⌘3 Settings, ⌘4 Notifications, ⌘5 About).

15. **Dock badge for unseen hadiths (2026-12-18):** the owner asked for a red count on the Dock icon, like Slack, that shows hadiths that came while they were away and clears once they see them. `AppModel.seenUntil` (UserDefaults `seenUntil`, first launch = now) marks what was seen; `unseenCount` = delivered hadiths after it. Each planned `dh-` request carries `content.badge` = unseen now + its place in the plan, so macOS raises the badge on delivery even when the app is closed (closing quits it); `sameContent` compares the badge, so new numbers replace the pending requests. `updateBadge()` sets `NSApp.dockTile.badgeLabel` and, on macOS 14+, `setBadgeCount`. `markSeenIfVisible()` (app active, window visible, page Hadiths) sets `seenUntil` to now and reschedules; it runs on app activation, on switching to the Hadiths page, half a second after the window opens, and when a hadith arrives while the list is in front. Book reminders and test notifications carry no badge.

16. **Version 1.1.0 (2026-12-18):** default `VERSION` in `scripts/build_app.sh` raised from 1.0.0 to 1.1.0 for the Books page and the Dock badge (shown on the About page).

17. **Pick the reminder's book (2026-12-18):** the owner asked that the user can choose which book the reminder is for. Books page: a "কোন বইয়ের রিমাইন্ডার" / "Book to be reminded of" picker (unread books of the subject) in the Reminder section, and a bell button on every unread row (filled gold on the picked book). Saved per subject in UserDefaults `chosenBooks` (subject id as text → slug), so each subject keeps its pick. `currentBook` = the picked book if still unread, else the first unread. Marking the picked book read moves the pick to the next unread book after it (wrapping to the top). Snapshot option `DAILYHADITH_CHOOSE=<index>`.

18. **Self-update from GitHub Releases (2026-12-18):** the owner wanted colleagues to stop needing zips: automatic updates plus a manual option "like other apps". `Updater.swift`: feed `https://api.github.com/repos/nayanchamp7/dailyhadith/releases/latest` (public repo, no sign-in; `DAILYHADITH_UPDATE_URL` overrides it for tests). Version = tag minus "v"; asset = the first `.zip`. Install: download, `ditto -x -k`, check bundle id and version, `codesign --verify --deep`, `FileManager.replaceItemAt` on `Bundle.main.bundleURL` (refused when running from AppTranslocation). Automatic: 20 s after launch and every 6 h, quiet (no notice; owner rule), state shown only on About; setting `autoUpdate` (default on). Manual: About › "আপডেট দেখুন" and the app-menu item "আপডেট দেখুন…"; texts: "আপডেট খোঁজা হচ্ছে…", "আপনি সর্বশেষ ভার্সন (x) ব্যবহার করছেন।", "নতুন ভার্সন x নামানো হচ্ছে…", "ভার্সন x ইনস্টল হয়েছে। রিস্টার্ট করলে চালু হবে।" with "এখনই রিস্টার্ট করুন", "আপডেট করা যায়নি: …" (e.g. "এখনো কোনো আপডেট প্রকাশ হয়নি" while the repo has no release). `scripts/release.sh <version> [notes]` publishes (needs `gh`, not installed on 2026-12-18). Tested 2026-12-18 with a local server: 1.1.0 auto-installed 1.1.1, the About page showed the installed state, Restart reopened 1.1.1, manual check said up to date; temp files removed.

## 3. Owner's standing rules (apply in every session)

- **Never add Claude as author or co-author.** No `Co-Authored-By: Claude` line in commits, and no "Generated with Claude Code" line in PRs. The owner's git identity is the only author.
- **Never add a notice without asking first.** Do not add any notice, banner, toast, alert or inline message the owner did not ask for. Show the exact text and where it appears, and wait for a yes.
- **Never mute silently.** Anything left out, disabled or hidden must be recorded (what, where, why, how to restore) and told to the owner. The "Not included yet" list in the README holds these.
- Commit and push only when the owner asks.

## 4. Hadith data: how authenticity is ensured

- Source: [fawazahmed0/hadith-api](https://github.com/fawazahmed0/hadith-api) (Unlicense), downloaded by `scripts/build_dataset.py` into `Resources/hadiths.json`.
- hadithbd.com was checked first: it has **no public API or MCP**, and its robots.txt blocks AI crawlers. It is not used.
- **Collection: Sahih al-Bukhari only.** Every hadith in it is Sahih by scholarly consensus, and its numbers match sunnah.com, so the reference and the link (`https://sunnah.com/bukhari:N`) always point to the same hadith.
- **Popularity / strength filter:** keep only hadiths whose Bangla text also cites Sahih Muslim, meaning they are agreed upon (*muttafaqun 'alayh*), the highest grade and the most quoted.
- **Quality filters:** a translation exists in all 8 languages; the Bangla has no chapter headings mixed in (no Arabic script inside it); the English is a narrated saying ("Narrated…", with a quote); and it is short enough for a notification (Bangla ≤ 550 characters, English ≤ 500).
- Result: **520 hadiths**. Languages: Bangla, English, Urdu, Indonesian, Turkish, French, Russian, Tamil (+ Arabic always).
- Each record: `n` (Bukhari number), `book`, `bookHadith`, `bookName`, `ara`, `t` {lang: text}.

### Not included yet (recorded on purpose)

- **Sahih Muslim as a separate source.** In this dataset its numbers are sequential, not the standard Fuad Abdul Baqi numbering sunnah.com uses, so links would point to the wrong hadith. To add it back: map to the standard numbering, then add `muslim` in `build_dataset.py` with a `sunnah.com/muslim:N` link.
- **Scholar review.** The texts are used as the dataset has them. A qualified person should review the Arabic and Bangla in `hadiths.json` before any public release.
- **Translation rights.** The Bangla translator isn't named in the dataset (the texts cite Islamic Foundation and Adhunik Prokashoni numbers). Confirm permission before a public release.
- **Translation-review note in the UI:** the owner was offered three options (only offer reviewed languages / show only reviewed hadiths / show a note on unreviewed translations). No answer was given. Currently all 8 languages are offered **with no note**.

## 5. Architecture

Swift + SwiftUI, built with **Swift Package Manager and the Command Line Tools only** (no Xcode on this Mac). An AppKit `AppDelegate` manages the menu bar item and the window. It is a normal **Dock app** (activation policy `.regular`, no `LSUIElement`) with the app icon in the Dock, plus a star in the menu bar. Closing the window quits the app (owner request, 2026-12-14); scheduled notifications are held by macOS and still arrive. Launched at login it starts without a window and stays running until quit. Clicking the Dock icon reopens the window. DailyHadith › Settings… (⌘,) opens the Settings page. The owner asked for the Dock icon on 2026-12-11; before that it was menu-bar only.

| File | Role |
|---|---|
| `Package.swift` | Executable target `DailyHadith`, macOS 13 |
| `Sources/DailyHadith/DailyHadithApp.swift` | App entry, `AppDelegate`: menu bar star icon and menu (Hadiths, Settings, Enable Notifications, Quit), window, notification delegate (banner while app is open, click opens the list at that hadith), timers |
| `AppModel.swift` | Settings (UserDefaults), scheduling, permission, launch at login (`SMAppService`), plan file, diagnostic log |
| `Hadith.swift` | `Hadith` model, `HadithStore` (loads bundled JSON), `HadithLanguage` (names, fonts, Bangla digits, system default) |
| `Views.swift` | `RootView`, `Sidebar`, `HadithListView` + `HadithCard`, `SettingsView`, `NotificationsView` |
| `Theme.swift` | Colours, fonts, `Emblem`, `EightPointStar`, `KiswaPattern`, `HizamBand`, `PageHeader`, `GoldDivider`, `GreenButtonStyle` |
| `AppIcon.swift` | App icon artwork (rendered to `Resources/AppIcon.icns`) |
| `Snapshot.swift` | **Debug builds only**: renders each page to PNG for visual checks |
| `scripts/build_dataset.py` | Builds `Resources/hadiths.json` |
| `scripts/build_app.sh` | Builds `build/DailyHadith.app` (Info.plist, app icon, ad-hoc signing) |
| `scripts/make_icon.sh` | Renders the icon and builds `AppIcon.icns` |

### Scheduling logic

- macOS cannot pick a random hadith when a repeating notification fires, so the app **plans ahead**: one non-repeating calendar notification per slot, each with its own hadith, up to **60 pending** (macOS allows 64), so about 29 days at 2/day and about 10 days at 6/day.
- `reschedule()`: entries whose time has passed move to `delivered` (the in-app list) and `used`; all pending requests are removed and the coming days are planned again from hadiths not yet used in this cycle. When all 520 are used, the cycle resets.
- Runs on: launch, any settings change, window open, every 15 minutes, wake from sleep, day change, and when a notification is shown or clicked.
- Saved in `~/Library/Application Support/DailyHadith/plan.json` (`delivered`, `upcoming`, `used`).
- Notification: title "DailyHadith", subtitle = reference in the chosen language, body = translation, `userInfo.n` = hadith number.
- **Launch at login** is on by default, so the schedule keeps getting topped up.
- On first launch, if permission is "not asked", the app shows macOS's Allow prompt and opens on the Enable Notifications page.

### Diagnostics

`~/Library/Application Support/DailyHadith/debug.log` (kept under 100 KB): permission status, permission request result, scheduling count and errors, test notification result.

## 6. Design (current)

- **Header (every page):** kiswa black (`#161513` → `#070707`) with a faint gold eight-pointed-star pattern; page title in Cochin bold with a metallic gold gradient; subtitle in light cream. Below it, the **hizam band**: plain black with **one fine gold line at the top and bottom**, the shahada in **Diwan Thuluth** in gold, small gold star medallions, and side lines that fade out.
- **Sidebar:** the same kiswa black and star pattern as the header. Brand = gold star emblem + "DailyHadith" (Cochin, gold) + "حديث كل يوم" (Farah). Selected item: emerald tint with a gold gradient border; a gold dot on Enable Notifications when permission is off; a "Next hadith" box at the bottom.
- **Gold:** metallic gradient stops `#A67C1B, #F3D677, #D4AF37, #FBE9A4, #B8902A`. Bright gold only on black or green; on light cards, use deep gold `#7A5A0E` for readability.
- **Content area:** parchment `#F5EFE0` (dark mode `#0D1210`); cards ivory `#FFFDF6` (dark `#16201B`) with a gold hairline border and a short gold "crown" at the top edge.
- **Fonts (all ship with macOS):** Cochin for titles, **Damascus** for hadith Arabic (chosen from 12 Arabic fonts for its clean vowel marks), Kohinoor Bangla, Noto Nastaliq Urdu, Hoefler Text for Latin scripts, system font for Russian and Tamil. Diwan Thuluth for the band, Farah for the sidebar subtitle.
- **Emblem / icons:** an eight-pointed star (Rub el Hizb) in gold with an emerald centre. It's used for the brand, the empty state, the app icon (green rounded square, gold frame) and the menu bar (template star icon). The owner rejected the earlier moon.
- **Card contents:** reference (in the language's own digits for Bangla) + "Sahih" chip + date ("Today at…", "Tomorrow at…"); Arabic (right-to-left, selectable); gold star divider; translation; book name and in-book number; "sunnah.com/bukhari:N" link; Copy button (copies Arabic + translation + reference + link).

### Accessibility and usability

- **Contrast:** every text colour pair meets WCAG AA (≥ 4.5:1) in light and dark mode; 16 pairs measured.
- **Settings:** text size (Small 0.9 / Default 1.0 / Large 1.15 / Extra large 1.3) for Arabic and translation.
- **VoiceOver:** labels for references, grade, date, link and Copy (Copy also announces "Copied"); headers marked; decorative pattern, band and emblem hidden.
- **Keyboard:** ⌘1 Hadiths, ⌘2 Books, ⌘3 Settings, ⌘4 Enable Notifications, ⌘5 About; hover tooltips on the Sahih chip, the link, Copy and the test button.
- **Reduce Motion:** respected when scrolling to a hadith.
- **Unasked help texts left out on purpose** (owner rule on notices): "Arabic is always shown…", a Login Items tip, a hadith-source line, and two status sentences.

## 7. Build, run and test

```bash
cd "/Users/webappick/Local Sites/dailyhadith"
./scripts/build_app.sh            # release build → build/DailyHadith.app (ad-hoc signed)
open build/DailyHadith.app
./scripts/make_icon.sh            # only when the icon artwork changes
python3 -I scripts/build_dataset.py <download-dir> Resources/hadiths.json   # only to rebuild data
```

Visual check without a screen-control tool (debug build, run from the repo folder):

```bash
swift build
BIN="$(swift build --show-bin-path)/DailyHadith"
DAILYHADITH_SNAPSHOT=/tmp/shots DAILYHADITH_LANG=ben "$BIN"                 # light, allowed
DAILYHADITH_SNAPSHOT=/tmp/shots DAILYHADITH_DARK=1 DAILYHADITH_SUFFIX=-dark "$BIN"
DAILYHADITH_SNAPSHOT=/tmp/shots DAILYHADITH_EMPTY=1 DAILYHADITH_AUTH=0 DAILYHADITH_SUFFIX=-off "$BIN"
```

Writes `hadiths.png`, `settings.png` and `notifications.png` (with suffix). Preview mode makes no calls to the notification system and saves nothing.

### Lessons learned (do not repeat)

- **Never create a second `.app` with the same bundle ID** (e.g. a debug copy in a temp folder). macOS linked notifications to that copy and refused permission without a prompt ("Notifications are not allowed for this application", UNErrorDomain code 1). Fix: delete the copy, `lsregister -u` it, `lsregister -f` the real app, relaunch. Use the unbundled debug binary with `DAILYHADITH_SNAPSHOT` for screenshots instead.
- The unbundled binary crashes if it touches `UNUserNotificationCenter` (no bundle proxy). That's why preview mode skips those calls.
- The computer-use tool could not target the self-built app (not in the app index), so visual checks rely on snapshots.
- In SwiftUI `Text("…\(n)")` formats integers with thousands separators ("6,018"). Use `Text(verbatim:)` for hadith numbers.
- `NavigationSplitView`'s sidebar didn't render in `cacheDisplay` snapshots; the custom `Sidebar` is used instead.
- HTTPS push needs credentials that aren't set up; the SSH remote works.

## 8. Status

- Done and confirmed by the owner: notifications arrive (test notification received).
- Done: all requirements in section 2; two commits pushed (`3ed2b29` first app, `c777f18` redesign), plus this summary.
- Verified only by snapshots: the final visual design. Not checked live in the window.
- Not verified: macOS actually accepting the launch-at-login item (check System Settings › General › Login Items).

## 9. Open decisions and next steps

1. **Translation review note**: pick one of the three options in section 4, or keep as is.
2. **Scholar review** of `hadiths.json` (Arabic + Bangla) and **Bangla translation rights** before any public release.
3. **Sahih Muslim**: map to standard numbering if more hadiths are wanted.
4. **Distribution**: sign with an Apple Developer ID and notarize, so other Macs don't need right-click › Open; optionally make a `.dmg`.
5. **Install**: copy `build/DailyHadith.app` to `/Applications` for daily use.
6. Optional: consider whether the hover tooltips should stay (the owner hasn't commented).

## Notification limit and rebuilds (found 2026-12-11)

- macOS keeps about 64 pending notifications per app. Anything over that is dropped with "Too many requests" (visible in `log show --predicate 'process == "usernoted"'`).
- An ad-hoc signed build counts as a new sender every time it is rebuilt. Each build's pending requests stay with macOS and still count. A build can only remove its own requests, by any method.
- Many rebuilds in one day filled the quota, so the 10:15 hadith on 2026-12-11 was dropped. It was not related to the app being open: banners do show while the app is in front (`willPresent` returns banner, list, sound).
- Scheduler now: one identifier per time slot (`dh-<epoch>`), keeps already-planned slots, changes only what differs, keeps 30 pending (was 60), and checks again after 3/6/9 s to re-add anything macOS dropped (`sync` lines in `debug.log`).
- Diagnostic: `open --env DAILYHADITH_SEND_TEST=1 build/DailyHadith.app` sends a test notification 2 s after launch.
- Open: a stable signing identity would keep one sender across rebuilds; the requests left by today's builds still need clearing.
