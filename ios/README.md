# Bearing on iPhone

For automatic internal beta delivery, follow the [one-time TestFlight setup](TESTFLIGHT.md).

Open Bearing.xcodeproj in Xcode 16 or later on your Mac. Choose the Bearing target, select your team under Signing & Capabilities and set a unique bundle identifier if required. Select a connected iPhone with iOS 17 or later and click Run. Enable Developer Mode when prompted. A free personal team normally requires rebuilding after seven days. TestFlight requires Apple Developer Program enrollment.

This is SwiftUI source. The phone connects directly to the Bearing Supabase project. The destination is fixed in the app. Sign in with your private Bearing credentials. Device authentication is required. Only the public project configuration is stored in the project. After a successful cloud sign-in and any required MFA, Bearing keeps the rotating refresh token in this iPhone’s passcode-protected Keychain. It never saves your password or MFA code. Opening Bearing triggers device authentication and reconnects to the server. If offline, retry Unlock Bearing when connected. Account → Sign out clears the saved session. You can also sign out locally from the locked screen. Removing the phone passcode, a revoked session or an expired refresh token can require a fresh sign-in.

Install over the existing app using the same team and bundle ID. Sign in once, force-quit, reopen and confirm that device authentication restores your tasks. Check that sign-out followed by a relaunch returns to the login screen.

Use “Open on this iPhone only” for an isolated device store. It does not merge with the web database. In Account, prepare an export and save it to Files before deleting the app. Exports use the encrypted .bearing format. Keep the passphrase separate from the file. Import into an empty web planner. Previous JSON backups remain unencrypted.

## Authenticator sign-in

Install this build before enabling an authenticator on the web. On the HTTPS website, choose Set up authenticator in the footer before connecting Google. Save the setup key in a secure recovery vault, enter the key in your authenticator and confirm with the current six-digit code. Sign out and back in on your devices. A verified factor is enforced by the database. If you lose the factor, the project administrator must verify your identity and reset it in Supabase Auth. Email recovery alone does not satisfy MFA.

Test on device before relying on it. Add a task, swipe it to edit, complete a repeating task, switch timers, check a habit and save a research note. Pull to refresh on each tab to retrieve changes from the web. The bell schedules optional local reminders. Check that the app locks on backgrounding and that denying notification access leaves the planner usable.

## Build verification
On a Mac with Xcode installed and selected, run `./check.sh` here. It runs model tests, then compiles unsigned device and simulator builds. To install, choose your team in Xcode, choose your phone as the destination, and use Product > Run. The device build in CI is unsigned and cannot be installed directly. The bundle identifier defaults to net.simiele.bearing. Use a unique suffix if your personal team cannot register that identifier.

## Test notifications
After unlocking Bearing, tap the bell on Tasks, then Send test in 10 seconds. Allow notifications. You can leave Bearing open or lock the phone. Check Focus and Scheduled Summary if you do not see the alert. Set your morning and evening times, tap Save daily reminders, and confirm that both dates appear under Next scheduled alerts. These are local alerts, independent of the website and APNs. No task details are included. Turn them off in Briefings before removing your account on a shared phone.

## Planning and calendar access

Install this version before editing timed tasks. An older app may drop time fields when it saves. Use Day or Waiting and enable Schedule a time. Start times follow the device’s local clock. A missed time stays on its original date as the task rolls forward. Repeat times carry to the next task on completion. Use the bell to opt into start alerts. Refresh on the phone after web edits to update the next 56 pending alerts.

To see a Google calendar in Today, enable your Google account in iPhone Settings → Apps → Calendar → Calendar Accounts. Tap Show a Google or Apple calendar and grant calendar access, then choose one calendar. Bearing reads events locally for today. It does not save them in the planner. Swipe left on a scheduled task and tap Google Calendar to share its title and interval with Google for review. Saving the draft creates a separate event. Later changes do not sync.

## Quick capture and Today widgets

Type into Quick add on Tasks and press Return. It saves for today using the selected business, or Unsorted when All is selected. Use the toolbar + for time, duration, repeat and other details.

Open Bearing once after installing, then add Bearing Today from the iPhone widget gallery. Small shows the unfinished count and scheduled minutes. Medium adds up to three titles. Tap + to capture. The timestamp reflects the last update from the app. Refresh Bearing after web changes and each morning. iOS controls widget refresh timing. Widget titles are visible to anyone viewing your unlocked Home Screen. The extension receives a separate device-only Keychain snapshot, never the session.

Under the bell, enable Notify at start and schedule a timed task a few minutes ahead. Hold its alert. Snooze schedules another alert in 15 minutes. Complete and Tomorrow open Bearing and require unlock. Tomorrow keeps the time and original deadline. Task names are hidden by default. The generic 10-second test alert has no task actions.
