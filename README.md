# Acoustic Connect Sample Apps for iOS

Two sample apps demonstrating integration with the
[Acoustic Connect iOS SDK](https://github.com/go-acoustic/ConnectDebug-SP).

| App | UI framework | Covers |
|-----|--------------|--------|
| [`ConnectSampleApp`](ConnectSampleApp) | SwiftUI | Push notifications, identity, behaviour capture |
| [`ConnectSampleAppUIKit`](ConnectSampleAppUIKit) | UIKit | Identity and behaviour capture — no push |

Both drive the same feature code from [`Shared/`](Shared), so the only
difference between them is the UI layer. The UIKit app is analytics-only on
purpose: push behaviour does not depend on the UI framework, while behaviour
capture does — screen-view emission, control capture and masking take different
routes in UIKit and SwiftUI. It needs no certificates, provisioning profiles or
notification extensions, so it is the quicker of the two to run.

Start with `ConnectSampleApp` unless you specifically want the UIKit surface.

Use these alongside the
[Integration Guide](docs/integration-guide.md)
to see a working implementation of push registration, notification handling, and
identity logging.

---

## What's included

| Feature | Description |
|---------|-------------|
| **Push registration** | Manual mode (default) with commented-out automatic alternative |
| **Notification authorization** | Request and display push permission status |
| **Notification Service Extension** | Rich push support (images, expanded content) |
| **Notification Content Extension** | Custom notification UI |
| **Analytics capture** | Enabled by default — events, screenshots, and screen visits out of the box |
| **Identity logging** | Log `loggedIn` and `accountRegistered` signals and view recent history |
| **Test payloads** | `.apns` files for simulator push testing |

---

## Getting started

For the complete step-by-step walkthrough — including Apple Developer portal
setup, APNs key configuration, dependency installation (SPM, CocoaPods,
Carthage), and troubleshooting — see the
**[Integration Guide](docs/integration-guide.md)**.

The quick-start steps below assume you've completed the prerequisites in the
guide.

### 1. Clone the repository

```bash
git clone https://github.com/go-acoustic/Acoustic-Connect-Mobile-Sample-App-iOS.git
cd Acoustic-Connect-Mobile-Sample-App-iOS
```

### 2. Open in Xcode

```bash
open ConnectSampleApp/ConnectSampleApp.xcodeproj
```

For the UIKit sample, open `ConnectSampleAppUIKit/ConnectSampleAppUIKit.xcodeproj`
instead. It needs no credentials beyond the app key and collector URL, and no
Apple Developer portal setup at all.

Xcode will automatically resolve the Connect SDK Swift Package dependency.

### 3. Configure your credentials

Open `ConnectSampleApp/ConnectSampleApp/Services/ConnectSDKManager.swift` and replace the
placeholder values:

```swift
private enum ConnectConfiguration {
    static let appKey = "YOUR_APP_KEY"       // <-- your Acoustic app key
    static let postURL = "YOUR_POST_URL"     // <-- your collector URL
    static let appGroup = "YOUR_APP_GROUP_ID" // <-- your app group id
}
```

### 4. Build and run

Select the **ConnectSampleApp** scheme and run on a device or simulator.

---

## Project structure

```
Shared/                              # UI-free feature code, used by both apps
  Identity/IdentityStore.swift       # Identity signalling and history
  Behaviour/BehaviourStore.swift     # Behaviour capture calls
  Support/ConnectProfile.swift       # -connectProfile launch argument for automated tests

ConnectSampleApp/                    # SwiftUI sample — push, identity, behaviour
  ConnectSampleApp/
    App/
      AppDelegate.swift              # SDK init + APNs token forwarding (manual mode)
      ConnectSampleApp.swift         # @main SwiftUI entry point
    Services/
      ConnectSDKManager.swift        # SDK lifecycle, authorization, credentials
      NotificationDelegate.swift     # UNUserNotificationCenterDelegate (manual mode)
    Scenes/
      PushDemo/                      # Push authorization UI
      IdentityDemo/                  # Identity logging UI
      BehaviourDemo/                 # Behaviour capture UI
    Resources/
      Assets.xcassets                # Acoustic brand colours and images
  ConnectNSE/                        # Notification Service Extension (rich push)
  ConnectNCE/                        # Notification Content Extension (custom UI)
  TestPayloads/                      # .apns files for simulator testing

ConnectSampleAppUIKit/               # UIKit sample — identity and behaviour only
  ConnectSampleAppUIKit/
    App/                             # AppDelegate + SceneDelegate, tab bar
    Scenes/                          # Identity and Behaviour view controllers
    Components/                      # Card and control helpers

docs/
  integration-guide.md               # Full integration guide
```

---

## Manual vs automatic push mode

The sample app defaults to **manual mode**, where your app handles push
registration and notification callbacks explicitly. This is the more
educational setup because you can see exactly what happens at each step.

To switch to **automatic mode** (SDK handles token registration and callbacks):

1. In `ConnectSDKManager.swift`, follow the inline comments in `start()` to
   swap the `pushConfig`
2. Remove the `UNUserNotificationCenter.delegate` line
3. In `AppDelegate.swift`, remove the token forwarding methods

> **Note:** Both modes still require you to request notification permission from
> the user. See the [Integration Guide](docs/integration-guide.md#9-request-notification-authorization)
> for details.

Both approaches are documented with inline comments in the source code.

---

## Firebase target

[`ConnectSampleAppFirebase.xcodeproj`](ConnectSampleApp/ConnectSampleAppFirebase.xcodeproj)
is a separate project next to `ConnectSampleApp.xcodeproj`. Its app target,
`ConnectSampleAppFirebase`, shares the code, bundle id and extensions of
`ConnectSampleApp` and adds
[Firebase Messaging](https://github.com/firebase/firebase-ios-sdk) next to
Connect in manual push mode. Connect keeps handling pushes as before; Firebase
configures itself at launch, takes the APNs token on its own (method swizzling
stays on) and issues an FCM token. The token is logged as
`[FCM] token: <token>` and shown on the Push tab in a text with the
accessibility identifier `fcmToken`.

It is a separate project so that `ConnectSampleApp` does not resolve or link
Firebase. Both apps have the same bundle id, so installing one replaces the
other on a device or simulator.

To run it:

1. In the [Firebase console](https://console.firebase.google.com), create a
   project, add an iOS app with the bundle id
   `co.acoustic.mobile.connect.new.demo.external.ConnectPushSampleApp`, and
   upload an APNs key under Project settings > Cloud Messaging.
2. Download `GoogleService-Info.plist` and put it in
   `ConnectSampleApp/Firebase/`. Git ignores the file; do not commit it.
   Without it the build fails with a missing-file error.
3. Open `ConnectSampleApp/ConnectSampleAppFirebase.xcodeproj`, select the
   **ConnectSampleAppFirebase** scheme and run it on a device or simulator,
   with the Connect credentials set as in *Configure your credentials*.

---

## Analytics capture

The SDK captures user interactions, screen visits, and screenshots
**automatically** with no additional configuration. This is powered by the
`basicAnalytics` layout default — when no `ConnectLayoutConfig.json` file is
present, the SDK enables sensible defaults for all screens:

- User events (taps, swipes, text changes)
- Screen transition tracking
- Screenshots for session replay
- Default sensitive data masking (digits, letters, symbols)

For per-screen customisation (e.g., disabling capture on specific screens or
adding custom masking rules), add a `ConnectLayoutConfig.json` to your app
bundle. See the [Integration Guide](docs/integration-guide.md#analytics-configuration)
for details.

---

## SDK configuration profiles (automated tests)

An automated test can start either sample under a named SDK configuration, so
one build covers several. Pass the name as the launch argument
`-connectProfile <name>`. With no argument, or an empty one, the sample starts
with the configuration described above.

| Profile | What it sets |
|---------|--------------|
| `session-timeout-1m` | The sample's configuration, with the advanced setting `SessionTimeout` at `1`. The SDK multiplies the value by 60000 ms, so the unit is minutes (default `30`). |
| `no-screenshots` | The sample's own layout (`ConnectLayoutConfig.json`, masking rules included) with `ScreenShot` set to `false` in `GlobalScreenSettings`, so no screen is captured with a screenshot. |
| `sdk-defaults` | The SDK's layout and advanced defaults: `ConnectConfig.Layout.basicAnalytics` instead of the bundled layout file, and none of the sample's advanced settings (`button:click` stays at the SDK default, `0`). Push is configured as without a profile. |

A name that matches none of these is ignored: the sample starts as it does
without a profile and shows the name as unknown.

The profile applies when the SDK starts, so launch the app fresh. Relaunch
without the argument to return to the default.

```bash
# Simulator
xcrun simctl terminate booted <bundle id>
xcrun simctl launch booted <bundle id> -connectProfile session-timeout-1m
```

```swift
// XCUITest
app.launchArguments = ["-connectProfile", "session-timeout-1m"]
app.launch()
```

Appium (XCUITest driver): terminate the app, then `mobile: launchApp` with
`{"bundleId": "<bundle id>", "arguments": ["-connectProfile", "session-timeout-1m"]}`.

The Behaviour tab's hub screen shows the profile the launch took, in a text with
the accessibility identifier `txt_connect_profile`:

| Launch | Text |
|--------|------|
| no argument | `Profile: default` |
| `-connectProfile no-screenshots` | `Profile: no-screenshots` |
| `-connectProfile misspelt` | `Profile: unknown misspelt` |

The mapping lives in [`Shared/Support/ConnectProfile.swift`](Shared/Support/ConnectProfile.swift)
and is applied in `ConnectSDKManager` before `ConnectSDK.shared.enable(with:)`.

---

## Identity logging

`ConnectSDKManager` exposes two helpers for associating a device with a known
user. Both forward to `ConnectSDK.shared.identity.log` and update the recent
identity history shown in the demo UI.

| Method | Signal | When to call |
|--------|--------|--------------|
| `logUserLoggedIn(identifierName:identifierValue:additionalParameters:)` | `loggedIn` | After a successful sign-in |
| `logUserRegistered(identifierName:identifierValue:signalType:additionalParameters:)` | `accountRegistered` | After a successful sign-up |

```swift
ConnectSDKManager.shared.logUserLoggedIn(
    identifierName: "email",
    identifierValue: "jane@example.com"
)
```

`identifierName` is the identifier type configured in Connect (for example,
`email` or `customerId`); `identifierValue` is the user's value for that
identifier. `additionalParameters` attaches optional context to the signal —
defaults are `["loginMethod": "email"]` and `["registrationMethod": "email"]`.

See the Connect docs for
[sign-in](https://developer.goacoustic.com/acoustic-connect/docs/identify-users-at-sign-in-ios)
and
[registration](https://developer.goacoustic.com/acoustic-connect/docs/identify-users-at-registration-ios)
identity flows.

---

## Testing push notifications in the simulator

Drag any `.apns` file from `ConnectSampleApp/TestPayloads/` onto the running simulator to
deliver a test push notification:

| Payload | Action |
|---------|--------|
| `open-app.apns` | Simple notification that opens the app |
| `open-url.apns` | Opens a URL with action buttons |
| `open-dialer.apns` | Opens the phone dialer |
| `rich-push.apns` | Rich notification with image and expanded content |

---

## Documentation

- **[Integration Guide](docs/integration-guide.md)** — Full step-by-step guide
  covering Apple Developer portal setup, SDK installation, push configuration,
  extensions, testing, and troubleshooting

---

## License

Copyright (C) 2026 Acoustic, L.P. All rights reserved.
