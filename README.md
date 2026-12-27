# ⛺ Home Scouting Tracker

[![Live demo](https://img.shields.io/badge/demo-live-2ea44f?logo=github)](https://bnelford.github.io/home-scouting/)
[![Pages deployment](https://github.com/bnelford/home-scouting/actions/workflows/pages/pages-build-deployment/badge.svg)](https://github.com/bnelford/home-scouting/actions/workflows/pages/pages-build-deployment)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Single HTML file](https://img.shields.io/badge/install-none%20%E2%80%94%20single%20HTML%20file-004B23)
![Works offline](https://img.shields.io/badge/works-offline-C4A35A)
[![Open issues](https://img.shields.io/github/issues/bnelford/home-scouting)](https://github.com/bnelford/home-scouting/issues)

**A free, single-file progress tracker for dads leading their boys through a Cub Scout → Eagle Scout equivalent path at home.**

Open one HTML file in your browser and track up to 8 boys through Foundations, the Cub ranks, Scout through First Class, Star, Life, Eagle, and the Eagle project. It has no install, no account, and no server. Your data stays on your device.

**▶ [Try it live](https://bnelford.github.io/home-scouting/)**

![Overview with three boys](docs/screenshot-overview.png)

---

## Features

- **Every rank in one place.** The tracker covers Foundations, Lion/Tiger, Wolf, Bear, Webelos, Arrow of Light, Scout, Tenderfoot, Second Class, First Class, Star, Life, Eagle-required areas, Eagle electives, final Eagle requirements, and the Eagle leadership service project.
- **Brothers side by side.** Each boy gets a colored column in every table. Hide a boy's columns with one click.
- **Autosave.** Checkmarks, dates, and notes save in your browser as you type.
- **Auto-dated sign-offs.** Checking a requirement fills in today's date. Each rank has a "signed off by" row.
- **Progress dashboard.** A bar for every rank and every boy, updated live.
- **Age-aware starting tracks.** Enter a birthdate to get a suggested starting point and a countdown to the 18th birthday. This helps when an older boy is starting late.
- **Running totals** for nights camped, miles hiked, service hours, and outings.
- **Oath & Law reflections** and a **Court of Honor** planner and log.
- **Backup and restore** to a JSON file, which also lets you move data between devices.
- **Print or save as PDF.** Hide the other boys first to print one boy's record.
- **Guided tour** that runs on first visit. Replay it with the **Tour** button.
- **Works offline.** It's one self-contained HTML file with no dependencies.

| Progress dashboard | Requirement sign-off |
|---|---|
| ![Dashboard](docs/screenshot-dashboard.png) | ![Requirements table](docs/screenshot-requirements.png) |

---

## Quick start

### Option 1 — Download the file (easiest)

1. Download [`index.html`](index.html). On GitHub, open the file, click **Download raw file** (⬇), and save it somewhere permanent, such as `Documents/Scouting/`.
2. Double-click it to open it in your browser.
3. Follow the tour. Add your boys, then start checking off Foundations.

### Option 2 — Clone the repo

```bash
git clone https://github.com/bnelford/home-scouting.git
cd home-scouting
open index.html          # macOS
# xdg-open index.html    # Linux
# start index.html       # Windows
```

### Option 3 — Host your own copy on GitHub Pages

Fork this repo. Then go to **Settings → Pages → Deploy from a branch → `main` / root**. Your tracker will be live at `https://<your-username>.github.io/home-scouting/`.

Data is still stored only in each visitor's browser. A hosted copy doesn't share progress between people or devices.

---

## iPhone and iPad app

The [`ios/`](ios/) folder has a native SwiftUI app. It needs iOS 17 or later and has no third-party dependencies.

- **Shared with the website:** requirements (the constants at the top of the script in `index.html`) and the backup format. Edit a requirement once and rebuild the app; backups open in either.
- **Separate:** the screens, and the Guide text in `ios/HomeScouting/Views/GuideView.swift`.

| Boys | One boy | Sign-off | Journal |
|---|---|---|---|
| <img src="docs/ios-boys.png" alt="List of boys with current rank and progress" width="200"> | <img src="docs/ios-boy.png" alt="One boy's rank, totals, and progress" width="200"> | <img src="docs/ios-rank.png" alt="Foundations checklist with each boy's initials" width="200"> | <img src="docs/ios-journal.png" alt="Reflections and Courts of Honor" width="200"> |

On iPad and the unfolded iPhone Duo, the list sits beside the details:

<img src="docs/ios-ipad.png" alt="iPad with the list of boys beside one boy's progress" width="480">

1. Install Xcode from the Mac App Store, then open `ios/HomeScouting.xcodeproj`.
2. Select the **HomeScouting** target. Under **Signing & Capabilities**, choose your team. If you aren't the repo owner, change the bundle identifier to something unique.
3. Pick a simulator or your connected device and press **Run**.

With a free Apple ID, an app installed this way stops opening after 7 days until you run it from Xcode again. A paid Apple Developer membership removes that limit.

To run the unit tests, press **⌘U** in Xcode. GitHub Actions also runs them on every pull request that changes the app or `index.html`.

The app has its own data, separate from any browser. To move existing progress over, click **Back up** in the browser, send the file to your device, and use **Settings → Restore from Backup…** in the app. Deleting the app deletes its data.

---

## How your data is stored

Everything is saved in your browser's `localStorage`. Nothing is sent anywhere.

Saved data is tied to:

- **the browser** (Chrome and Safari keep separate data),
- **the device**, and
- **where the page is opened from** (a file on your computer and a hosted copy keep separate data).

So:

- **Back up regularly.** Click **Back up** to download a `home-scouting-backup-YYYY-MM-DD.json` file. The Overview shows how long it has been since your last backup.
- **To switch devices or browsers**, download a backup on the old one. Then click **Restore from backup…** on the new one.
- **Clearing your browser's site data erases the tracker.** Private or incognito windows don't keep anything after you close them.
- **Start over** (in the Overview's *Your data* panel) wipes everything in this browser.

---

## Using the tracker

| Task | How |
|---|---|
| Add a boy | **Overview → + Add boy**. Set a name, color, and birthdate. |
| Record gaps and a catch-up plan | Fill in the **Gaps to close** and **Bridge plan** boxes on each boy's card. |
| Sign off a requirement | Check the box. The date fills in automatically and you can edit it. |
| Record who approved a rank | Fill in the **Rank signed off by** row at the bottom of each table. |
| Focus on certain boys | Click their name chips in the sticky bar to hide or show their columns. |
| Track the Eagle project | **Eagle Project** section. Pick a boy's tab. A stage counts as done once it has a date. |
| Log a reflection | **Reflections → + New reflection**. |
| Plan or log a Court of Honor | **Courts of Honor** section. |
| Print one boy's record | Hide the other boys with the chips, then click **Print**. |
| Replay the tour | Click **Tour** in the sticky bar. |

---

## Customizing the curriculum

All requirements live in one JavaScript array, `CURRICULUM`, near the top of the `<script>` block in `index.html`. Edit it in any text editor and reload the page.

```js
{ section: 'scout-ranks', ranks: [
  { id: 'scout', name: 'Scout Rank Equivalent', short: 'Scout',
    note: 'Optional italic note shown above the table.',
    reqs: [
      { id: 'oath',  text: 'Oath, Law, Motto, Slogan — memorize + explain' },
      { id: 'knots', text: 'Square knot, two half-hitches, taut-line',
                     detail: 'Smaller description under the requirement' },
      { id: 'elect', text: 'Elective', input: 'Which one?' },  // adds a per-boy text box
    ]},
]}
```

| Field | Purpose |
|---|---|
| `section` | Which page section the ranks render into. It must match a `<div data-section="…">` in the HTML. |
| `id` | **Stable key used to save progress.** Don't change it after people have started tracking. |
| `name` / `short` | Table heading / label in the dashboard. |
| `ages`, `badge`, `blurb`, `note` | Optional descriptive text. |
| `reqs[].text` | The requirement. Safe to reword at any time. |
| `reqs[].detail` | Optional secondary line. |
| `reqs[].input` | Optional per-boy text box. The value is its placeholder. |

To add a new rank, add an object to `ranks`. It appears in the page and in the dashboard automatically. Changing or removing a requirement's `id` orphans any saved checkmarks for it. They stay in the backup file but are no longer shown.

The other editable lists are in the same script: `PROJECT_STAGES` (Eagle project), `TOTALS` (running totals), `LAW` (reflection rows), and `COLORS` (column colors).

---

## Browser support

The tracker works in current versions of Chrome, Edge, Firefox, and Safari on desktop, tablet, and phone. On narrow screens, wide tables scroll sideways and the requirement column stays pinned.

## Contributing

Issues and pull requests are welcome, especially:

- corrections where the curriculum has drifted from current official requirements,
- accessibility improvements, and
- translations.

Please keep the project a **single dependency-free HTML file** so any dad can download and open it.

## Disclaimer

This is an independent educational tool. It is **not affiliated with, endorsed by, or official material of Scouting America / Boy Scouts of America**. Rank names are used descriptively to map a home curriculum onto a familiar structure. Completing this tracker doesn't confer any official rank. For official requirements, see [scouting.org](https://www.scouting.org/).

## License

[MIT](LICENSE)
