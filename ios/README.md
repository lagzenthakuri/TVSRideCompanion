# TVSRide for iOS

A SwiftUI dashboard for the TVS Ntorq and Raider clusters: finds the scooter,
connects, shows live telemetry, and sends the rider name and clock.

Not included, because iOS does not let an app do it: mirroring another app's
navigation, and showing the caller's number or SMS.

The protocol code is a Swift port of `app/src/main/java/dev/tvsopen/protocol`.
A change to a byte layout there must be made here too.

## Building

`.github/workflows/ios.yml` builds and tests every push touching `ios/`. There is
no committed Xcode project; on a Mac, run `xcodegen generate` in this folder.

## TestFlight

One-time setup by the Apple account holder:

1. Register an explicit bundle ID under Certificates, Identifiers & Profiles.
2. Create the app in App Store Connect with that bundle ID.
3. Create a **Team** API key with the **Admin** role under Users and Access →
   Integrations. Cloud signing for distribution is reported to need Admin.
   The `.p8` file downloads only once.
4. In the GitHub repository, create an environment named `testflight` with a
   required reviewer, so the key is only released to an upload someone approved.
   Set these on that environment (`gh secret set NAME --env testflight`):

| Kind | Name | Value |
| :--- | :--- | :--- |
| Variable | `APP_BUNDLE_ID` | the bundle ID from step 1 |
| Variable | `APPLE_TEAM_ID` | the 10-character team ID |
| Secret | `ASC_KEY_ID` | the API key's ID |
| Secret | `ASC_ISSUER_ID` | the issuer ID shown above the key list |
| Secret | `ASC_KEY_P8` | the contents of the `.p8` file |

To release, push a tag and approve the run:

```bash
git tag ios-v0.1.0 && git push <remote> ios-v0.1.0
```

The version comes from the tag and the build number from the workflow run. After
Apple finishes processing, add testers in App Store Connect. Internal testers
need no review; external testers need a beta review first.
