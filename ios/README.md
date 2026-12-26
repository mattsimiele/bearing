# Bearing on iPhone

Open Bearing.xcodeproj in Xcode 16 or later on your Mac. Choose the Bearing target, select your team under Signing & Capabilities and set a unique bundle identifier if required. Select a connected iPhone with iOS 17 or later and click Run. Enable Developer Mode when prompted. A free personal team normally requires rebuilding after seven days. TestFlight requires Apple Developer Program enrollment.

This is SwiftUI source. The phone connects directly to the Bearing Supabase project. Verify the prefilled settings and sign in with your private Bearing credentials. Device authentication is required. Only the public project configuration is stored in the project. Passwords and sessions are held in memory, so a fresh launch requires sign-in. Use the Account tab to sign out.

Use “Open on this iPhone only” for an isolated device store. It does not merge with the web database. In Account, prepare an export and save it to Files before deleting the app. Exports are plain JSON. Import them only to an empty web planner.

Test on device before relying on it. Add a task, swipe it to edit, complete a repeating task, switch timers, check a habit and save a research note. Pull to refresh on each tab to retrieve changes from the web. The bell schedules optional local reminders. Check that the app locks on backgrounding and that denying notification access leaves the planner usable.
