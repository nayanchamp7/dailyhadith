# DailyHadith

A Mac app (in the Dock, with a star icon in the menu bar) that sends an authentic hadith as a notification at set times each day (default 12:00 PM and 5:00 PM). Each hadith is shown in Arabic with a translation, its reference number, and a link to its page on sunnah.com.

## Pages

- **Hadiths**: the hadiths sent on one day, newest first, with Arabic, translation, reference, source link and a Copy button. A sticky date filter under the header picks the day (arrows, a large date button that opens a calendar, or Today / ⌘T); it opens on today.
- **ছবি কপি / Copy image** on every hadith card: copies the hadith as a picture (DailyHadith band, Arabic, translation, reference, sunnah.com link) to paste into any chat. The picture is always light, whatever the Mac's appearance.
- **Books** (বই, ⌘2): subject books from [hadithbd.com/books](https://www.hadithbd.com/books/) (21 subjects, 194 books, a static list in `Resources/books.json`). Pick a subject; the page shows the book to read now, with "Read the book" (opens it in the default browser) and "Mark as read", and the subject's whole list with a read circle and a link per book. A daily book reminder (off by default, 9:00 PM by default, on/off and time on the same page) names the first unread book of the subject; its "Read the book" button opens the book, a click opens the Books page. Pick which book the reminder names with "কোন বইয়ের রিমাইন্ডার" (unread books of the subject) or the bell on a book row; with none picked it is the first unread book. Mark the book read and the next reminder brings the next unread book after it. To refresh the list, edit `data/hadithbd-books.tsv` and run `python3 scripts/build_books.py`.
- **About** (পরিচিতি, ⌘5): what the app does, its version and source, and a note from the maker asking for a dua.
- **Settings**: times per day (1 to 6, default 2), a time picker per slot, **topics** to receive (multi-select, all by default), translation language (default Bangla), text size, **app language** (Bangla by default, or English), open at login.

The app's own words (menus, buttons, labels, dates and numbers) are in **Bangla by default**, since the first users are in Bangladesh. The DailyHadith logo and name stay as they are. Bukhari book names stay in English (the source has no Bangla names), and the time pickers in Settings are drawn by macOS in the Mac's own language.

- **Dock badge**: like Slack, a red number on the Dock icon counts the hadiths that arrived since you last looked at the Hadiths page. It counts up even while the app is closed (each scheduled notification carries its badge number). It goes away when the app is in front with the Hadiths page showing. Book reminders and test notifications do not add to it.

## Topics

The hadith source has no tags; its only grouping is Imam al-Bukhari's 97 books. DailyHadith groups whole books into 16 topics, so each hadith's topic comes from the book al-Bukhari placed it in:

| Topic | Bukhari books | Hadiths |
|---|---|---|
| Faith & Belief | 1, 2, 82, 91, 96, 97 | 24 |
| Knowledge & Qur'an | 3, 65, 66 | 22 |
| Purification | 4–7 | 17 |
| Prayer | 8–22 | 73 |
| Fasting & Ramadan | 30–33 | 16 |
| Zakat & Charity | 24, 51 | 21 |
| Hajj & Umrah | 25–29 | 26 |
| Death & the Hereafter | 23, 81, 92 | 47 |
| Good Manners | 53, 78, 79 | 47 |
| Family & Marriage | 55, 67, 68, 69, 85 | 25 |
| Trade & Dealings | 34–50, 52, 54 | 27 |
| Food, Dress & Health | 70–77 | 46 |
| Du'a & Remembrance | 80 | 13 |
| Prophets & Companions | 59–64 | 58 |
| Jihad & Expeditions | 56, 57, 58 | 43 |
| Law & Judgments | 83, 84, 86–90, 93–95 | 15 |

Only hadiths from the chosen topics are scheduled. Changing topics re-picks all upcoming hadiths. When every hadith in the chosen topics has been sent, a new cycle starts for those topics only. **Select all** and **Unselect all** sit above the grid; to get one topic only, unselect all and tick it. While no topic is ticked, the schedule keeps the last chosen topics, and the next tick replaces them.
- **Enable Notifications**: permission status, an Allow button, and steps for turning notifications on in System Settings.

## Design

- Kiswa header: a gold band with the shahada in Thuluth (the kiswa's script).
- Header and sidebar share the same kiswa black with a faint gold eight-pointed-star pattern; emerald and metallic gold accents.
- Emblem and app icon: an eight-pointed star (Rub el Hizb) in gold.
- Fonts: Cochin for titles, Damascus for hadith Arabic, Kohinoor Bangla for Bangla, Hoefler Text for Latin scripts. All ship with macOS.
- Light and dark mode. Every text colour meets WCAG AA contrast (4.5:1 or more). Text size setting, VoiceOver labels, ⌘1 to ⌘5 to switch pages, and Reduce Motion is respected.

## Hadith data

`Resources/hadiths.json` holds 520 hadiths and is built by `scripts/build_dataset.py` from [fawazahmed0/hadith-api](https://github.com/fawazahmed0/hadith-api) (Unlicense).

Selection rules:

- **Sahih al-Bukhari only.** Its numbers match sunnah.com, so the reference and the link always point to the same hadith.
- **Agreed upon (muttafaqun 'alayh).** Only hadiths whose Bangla text cites Sahih Muslim too: the strongest grade and the most widely quoted hadiths.
- **Complete and short.** A translation exists in all 8 languages, the Bangla has no chapter headings mixed in, and the text fits a notification.

Translations: Bangla, English, Urdu, Indonesian, Turkish, French, Russian, Tamil.

### Not included yet

- **Sahih Muslim as a separate source.** In this dataset its numbers are sequential, not the standard Fuad Abdul Baqi numbers that sunnah.com uses, so links would point to the wrong hadith. To restore: map the dataset's numbers to the standard numbering, then add `muslim` in `build_dataset.py` and a `sunnah.com/muslim:N` link.
- **Scholar review.** The texts come from the dataset as they are. Have a qualified person review `hadiths.json` (at least the Arabic and Bangla) before a public release.
- **Translation rights.** The Bangla translator is not named in the dataset (the texts cite Islamic Foundation and Adhunik Prokashoni numbers). Confirm permission before a public release.

## Updates

The app updates itself from this repo's GitHub Releases, so nobody needs a new zip.

- **Automatic** (on by default, a checkbox on the About page): 20 seconds after launch and every 6 hours the app asks GitHub for the latest release. A newer one is downloaded, checked (same bundle id, the version the tag names, a valid signature) and put in place of the installed app. It runs from the next launch.
- **Manual**: About › "আপডেট দেখুন" (or DailyHadith › "আপডেট দেখুন…" in the menu bar) checks at once and says what it found. After an install, "এখনই রিস্টার্ট করুন" restarts into the new version.
- **Publishing a version**: `./scripts/release.sh 1.2.0 "what changed"`. It sets the version, commits, tags `v1.2.0`, pushes, builds, zips and publishes the GitHub release. Needs the GitHub CLI once: `brew install gh && gh auth login`.
- The first version with the updater still has to be installed by hand; every version after it arrives by itself. The app must be in Applications (macOS will not let an app opened straight from Downloads replace itself).
- Test without GitHub: serve a JSON like GitHub's (`tag_name`, `assets[].browser_download_url`) and open the app with `open --env DAILYHADITH_UPDATE_URL=http://127.0.0.1:8766/latest.json build/DailyHadith.app`.

## Build

Needs only the Xcode Command Line Tools (no Xcode).

```bash
python3 -I scripts/build_dataset.py ~/Downloads/hadith-data Resources/hadiths.json   # only to rebuild the data
./scripts/make_icon.sh                                                               # only to redraw the app icon
./scripts/build_app.sh                                                               # makes build/DailyHadith.app
open build/DailyHadith.app
```

Copy `build/DailyHadith.app` to `/Applications` for normal use. The app is signed ad hoc, so on another Mac the first launch needs right-click › Open.

## How notifications work

macOS cannot pick a random hadith when a repeating notification fires, so the app plans ahead: it schedules the next days (up to 60 notifications, about 29 days at 2 a day) with a different hadith each time, and refreshes this every time it runs, every 15 minutes, on wake and at midnight. A hadith is not repeated until all 520 have been sent. The list and schedule are saved in `~/Library/Application Support/DailyHadith/plan.json`.
