# Bearing • Internal TestFlight

Use Xcode Cloud for signing and delivery. GitHub Actions runs independent unsigned checks. Personal Apple passwords, certificates, API keys and provisioning profiles stay out of GitHub.

## One-time setup on the Mac

1. In Xcode choose **Source Control → Clone** or **Clone Git Repository** on the welcome screen. Paste `https://github.com/mattsimiele/bearing.git` and choose a fresh folder. Open **ios/Bearing.xcodeproj** from this clone on **main**. A downloaded ZIP has no Git connection.
2. In the Bearing target choose **Signing & Capabilities → All**, automatic signing and your paid Apple Developer team. Keep **net.simiele.bearing** and the shared **Bearing** scheme. Team selection can stay on your Mac. Xcode Cloud manages signing and build numbers. GitHub Actions runs the model and session tests independently.
3. Open the Report navigator with **⌘9** and choose **Cloud → Get Started**. Choose Bearing, approve access to just the bearing repository, and follow Apple's prompts. If prompted to create or confirm a record, use the existing matching app or create one for iOS with bundle ID **net.simiele.bearing**, English (US) and SKU **BEARING-IOS-01**. If the name is taken, try a unique App Store Connect name. The iPhone icon still says Bearing.
4. In the Cloud tab, Control-click Bearing → **Set Up Distribution** if offered. Apple may first ask you to complete a development build. Use the internal distribution workflow and disable any duplicate default workflow. Review any Apple agreements or account prompts yourself.
5. In [App Store Connect](https://appstoreconnect.apple.com/apps), choose Bearing → **TestFlight → Internal Testing → +**. Create **Personal**, add your own App Store Connect user and select automatic distribution if offered. Do not create a public link.
6. Under **Xcode Cloud → Workflows** edit the distribution workflow using the settings below. Apple's Cloud-specific post-action is important. The group checkbox alone does not handle Cloud builds.

## Workflow settings

| Setting | Value |
| --- | --- |
| Start condition | Branch Changes, main only. Choose the ios folder under file changes. Remove pull request and tag triggers. |
| Environment | Latest stable Xcode with iOS 26 SDK or newer. |
| Action | Archive, iOS, Bearing scheme, Release, TestFlight Internal Testing Only. |
| Post-action | TestFlight Internal Testing, Personal group. |
| Build number | Use Apple's increasing build number. Set Next Build Number higher than any prior upload if necessary. |

Choose **Start Build → main** once. After processing, check TestFlight for the build. If the group has no build, select the build and add it to Personal, then verify the workflow post-action. Resolve any **Missing Compliance** prompt in App Store Connect. Bearing uses Apple CryptoKit and CommonCrypto for encrypted backups and Apple's networking stack. The account holder must confirm export classification. Only if Apple’s questions establish that no non-exempt encryption is used, set the Cloud environment variable **BEARING_EXEMPT_ENCRYPTION_CONFIRMED** to **YES** for later builds. Revisit the answer if the encryption implementation changes.

## On the iPhone

Save and sync changes, then make an encrypted backup before replacing a development installation. Install [TestFlight](https://apps.apple.com/app/testflight/id899247664), accept the internal invitation, install Bearing, and turn on Automatic Updates in the Bearing beta details. Keep the existing install until you have a backup. The first switch may require signing in again.

After setup, changes to ios on main trigger the workflow. Apple must process builds before installation. TestFlight builds expire after 90 days. If there are no code changes, start a fresh build in App Store Connect before expiry. No Xcode is needed for that.

[Apple setup](https://developer.apple.com/documentation/xcode/configuring-your-first-xcode-cloud-workflow) · [TestFlight distribution](https://developer.apple.com/documentation/xcode/distributing-your-xcode-cloud-builds-through-testflight)
