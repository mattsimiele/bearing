# Bearing on iPhone

Open Bearing.xcodeproj in Xcode 16 or later on your Mac. Choose the Bearing target, select your team under Signing & Capabilities and set a unique bundle identifier if required. Select a connected iPhone with iOS 17 or later and click Run. Enable Developer Mode when prompted. A free personal team normally requires rebuilding after seven days. TestFlight requires Apple Developer Program enrollment.

This is SwiftUI source. The phone connects directly to the Bearing Supabase project. Verify the prefilled settings and sign in with your private Bearing credentials. Device authentication is required. Only the public project configuration is stored in the project. Passwords and sessions are held in memory, so a fresh launch requires sign-in. Use the Account tab to sign out.

Use “Open on this iPhone only” for an isolated device store. It does not merge with the web database. In Account, prepare an export and save it to Files before deleting the app. Exports are plain JSON. Import them only to an empty web planner.

Test on device before relying on it. Add a task, swipe it to edit, complete a repeating task, switch timers, check a habit and save a research note. Pull to refresh on each tab to retrieve changes from the web. The bell schedules optional local reminders. Check that the app locks on backgrounding and that denying notification access leaves the planner usable.

## Build verification
On a Mac with Xcode installed and selected, run `./check.sh` here. It runs model tests, then compiles unsigned device and simulator builds. To install, choose your team in Xcode, choose your phone as the destination, and use Product > Run. The device build in CI is unsigned and cannot be installed directly. The bundle identifier defaults to net.simiele.bearing. Use a unique suffix if your personal team cannot register that identifier.

## Test notifications
After unlocking Bearing, tap the bell on Tasks, then Send test in 10 seconds. Allow notifications. You can leave Bearing open or lock the phone. Check Focus and Scheduled Summary if you do not see the alert. Set your morning and evening times, tap Save daily reminders, and confirm that both dates appear under Next scheduled alerts. These are local alerts, independent of the website and APNs. No task details are included. Turn them off in Briefings before removing your account on a shared phone.
