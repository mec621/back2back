# Back2Back

A small Mac menu bar app for people with a lot of meetings.

- Your next meeting and a countdown sit in the menu bar.
- Click it to see today as a timeline, with a Join button on every meeting that has a video link.
- A banner appears at the top of your screen 2 minutes before each meeting so you can join in one click.

![Today's timeline](docs/day.png)

![The banner before a meeting](docs/banner.png)

Works with Zoom, Google Meet and Teams links. Needs macOS 14 or later.

## Install

**Download:** get [Back2Back.zip](https://github.com/mec621/back2back/releases/latest/download/Back2Back.zip), unzip it, and drag Back2Back into Applications.

The app is not signed with a paid Apple developer certificate, so the first time you open it macOS will block it. Go to System Settings > Privacy & Security, scroll down, and click **Open Anyway**. You only do this once.

**Or build it yourself**, which is the best option if you want to know exactly what you're running:

```bash
xcode-select --install
```

```bash
git clone https://github.com/mec621/back2back.git && cd back2back && ./scripts/install.sh
```

## Connect your Google Calendar

The first time you open Back2Back, a setup window walks you through two steps:

1. **Allow calendar access.** One click.
2. **Add your Google account to this Mac.** The button opens System Settings. Click **Add Account**, choose **Google**, sign in, and leave **Calendars** turned on.

Until both are done the menu bar says **Connect calendar**. After that it shows your next meeting.

Add as many Google accounts as you like (work, personal). Outlook, Exchange and iCloud calendars work the same way. You can reopen the setup guide or pick which calendars to show from the gear in the menu bar item.

## Privacy and security

Back2Back is built so it cannot leak your calendar, even by accident.

- **It cannot use the network.** The app runs in Apple's sandbox with no network permission, so macOS blocks it from connecting to anything. No servers, no analytics, no update checks. You can confirm this yourself with `codesign -d --entitlements - /Applications/Back2Back.app`.
- **It never sees your Google password.** You sign in to Google through macOS. Back2Back holds no passwords, tokens or API keys.
- **It only reads.** It asks macOS for calendar access and uses it to read today's events. It never creates, edits or deletes anything.
- **It only opens links it recognizes.** Calendar invites are written by other people, so Back2Back treats them as untrusted. A Join button only appears for `https` links on Zoom, Google Meet or Teams domains. Lookalike domains and other link types are ignored.
- **Nothing is stored except your settings:** which calendars to show, how many minutes before to alert, and whether to open at login.
- **No third-party code.** The app uses only Apple's frameworks. There are no dependencies to audit.

Only the repository owner can change this code. If you find a security problem, please open an issue.

## How the code is laid out

| Folder | What it does |
|---|---|
| `Sources/Back2BackCore` | Link detection, the timeline and the countdown text. No calendar or UI code. |
| `Sources/Back2Back` | The menu bar item, timeline, banner, settings and calendar reading. |
| `Tests/Back2BackChecks` | Checks for the core logic. Run with `swift run Back2BackChecks`. |
| `App` | The app's Info.plist and sandbox entitlements. |
| `scripts` | `build-app.sh` builds the app, `install.sh` builds and installs it. |

## Disclaimer

Back2Back is a personal project, shared as is, with no warranty and no support. It may miss a meeting, show the wrong time, or stop working after a macOS update, so don't rely on it as your only reminder for anything important. You use it at your own risk, and the author is not liable for anything that goes wrong, including missed meetings or lost data. The full terms are in [LICENSE](LICENSE).

Back2Back is not affiliated with or endorsed by Zoom, Google, Microsoft or Apple. Their names are used only to describe which meeting links and calendars it works with.

## License

[MIT](LICENSE). Free to use, copy and change.
