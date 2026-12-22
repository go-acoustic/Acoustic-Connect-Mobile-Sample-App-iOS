# Acoustic Connect iOS SDK — Push Notification Integration Guide

This guide walks through the complete integration of mobile push notifications
using the Acoustic Connect iOS SDK. It covers everything from Apple Developer
portal setup through to testing on a device.

For a working reference implementation, see the
[ConnectSampleApp](../ConnectSampleApp/) in this repository.

---

## Table of contents

1. [Prerequisites](#1-prerequisites)
2. [Apple Developer portal setup](#2-apple-developer-portal-setup)
3. [Upload APNs key to Acoustic Connect](#3-upload-apns-key-to-acoustic-connect)
4. [Add the SDK to your project](#4-add-the-sdk-to-your-project)
5. [Configure App Groups](#5-configure-app-groups)
6. [Configure entitlements](#6-configure-entitlements)
7. [Configure Info.plist](#7-configure-infoplist)
8. [Initialize the SDK](#8-initialize-the-sdk)
9. [Request notification authorization](#9-request-notification-authorization)
10. [Analytics configuration](#10-analytics-configuration)
11. [Add the Notification Service Extension](#11-add-the-notification-service-extension)
12. [Add the Notification Content Extension](#12-add-the-notification-content-extension)
13. [Testing](#13-testing)
14. [Troubleshooting](#14-troubleshooting)

---

## 1. Prerequisites

- **Xcode 26.4.1** or later
- **iOS 15.1** or later deployment target
- An **Apple Developer Program** membership (push notifications require a paid account)
- An **Acoustic Connect** account with your app key and collector URL

---

## 2. Apple Developer portal setup

Push notifications require configuration in the Apple Developer portal before
any code changes.

### 2.1 Register an App ID

1. Go to [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list)
2. Click **Identifiers** > **+** to register a new App ID
3. Select **App IDs** > **App**
4. Enter a description and your **Bundle ID** (e.g., `com.yourcompany.yourapp`)
5. Under **Capabilities**, enable:
   - **Push Notifications**
   - **App Groups** (required for the Notification Service Extension)
6. Click **Continue** > **Register**

If your App ID already exists, edit it to enable these capabilities.

### 2.2 Create an App Group

1. Go to **Identifiers** > **+** > select **App Groups**
2. Enter a description and an identifier (e.g., `group.com.yourcompany.yourapp`)
3. Click **Continue** > **Register**

> **Important:** The App Group identifier must be identical across your main app
> and all notification extensions. A mismatch is one of the most common
> integration issues.

### 2.3 Create an APNs Authentication Key

Apple recommends using a key (`.p8` file) rather than certificates for push
authentication. A single key works across all your apps in the same team.

1. Go to **Keys** > **+**
2. Enter a name (e.g., "Acoustic Connect APNs")
3. Enable **Apple Push Notifications service (APNs)**
4. Click **Continue** > **Register**
5. **Download the `.p8` file** — Apple only lets you download it once
6. Note the **Key ID** displayed on the confirmation page
7. Note your **Team ID** (visible in the top-right of the portal, or under
   Membership)

> **Keep the `.p8` file safe.** If you lose it, you must revoke the key and
> create a new one.

### 2.4 Register extension App IDs

If you plan to use rich push (Notification Service Extension and/or
Notification Content Extension), register App IDs for each:

- `com.yourcompany.yourapp.NotificationServiceExtension`
- `com.yourcompany.yourapp.NotificationContentExtension`

Enable **App Groups** on each extension App ID and assign the same App Group
created in step 2.2.

---

## 3. Upload APNs key to Acoustic Connect

1. Log in to the **Acoustic Connect** dashboard
2. Navigate to the mobile push configuration section for your app
3. Upload the `.p8` file downloaded in step 2.3
4. Enter the **Key ID** and **Team ID**
5. Enter your app's **Bundle ID**
6. Save the configuration

<!-- TODO: Add exact navigation path and screenshots when dashboard UI is finalized -->

---

## 4. Add the SDK to your project

### Choose the modules

From version 2.3.18 the SDK is split into modules, released together under one
version. The beta packages (ConnectDebug-SP, AcousticConnectDebug) have them
from 2.3.18; a release package (Connect-SP, AcousticConnect) has them once its
version is 2.3.18 or later. Earlier versions ship only `Connect`: add it to
every target.

| Module | What it holds | Add it to |
|---|---|---|
| `Connect` | Every module below | The main app target |
| `ConnectCore` | Behavior capture, configuration and identity, with Tealeaf and EOCore | The main app target, instead of `Connect`, when the app does not use Connect push |
| `ConnectPush` | Push, including the app delegate hooks of `.automatic` push mode, with `ConnectCore` and `ConnectPushExtensions` | The main app target, instead of `Connect`, when you import the modules by name |
| `ConnectPushExtensions` | `ConnectNotificationService`, `ConnectNotificationContentExtension` and their handlers; links Apple frameworks only | The Notification Service and Content Extension targets |

- With `Connect`, the app imports `Connect` (`#import <Connect/Connect.h>` in
  Objective-C). With `ConnectCore` it imports `ConnectCore`; with `ConnectPush`,
  both `ConnectCore` and `ConnectPush`.
- An app that has `ConnectCore` without `ConnectPush` has no push:
  `ConnectSDK.shared.push` does not exist, a `push` setting passed to `enable`
  has no effect, and the SDK does not hook the app delegate.
- The extensions import `ConnectPushExtensions` and do not load the rest of the
  SDK. Extensions that link `Connect` and `import Connect` keep working.

### Option A: Swift Package Manager (recommended)

1. In Xcode, go to **File** > **Add Package Dependencies...**
2. Enter the repository URL:
   ```
   https://github.com/go-acoustic/ConnectDebug-SP
   ```
   > **Note:** This is the debug package. For production, use the release
   > package, `https://github.com/go-acoustic/Connect-SP`.
3. Set the version rule to **Up to Next Major Version** from `2.0.0`
4. Click **Add Package**
5. In the target selection dialog, add:
   - the **Connect** library to your **main app** target (or **ConnectCore**
     or **ConnectPush**, see [Choose the modules](#choose-the-modules))
   - the **ConnectPushExtensions** library to your **Notification Service
     Extension** target (if using rich push)
   - the **ConnectPushExtensions** library to your **Notification Content
     Extension** target (if using rich push)

The packages also have a product **ConnectWrapper** and a package trait
`Push`, off by default, for plugins of cross-platform frameworks.
`ConnectWrapper` links `ConnectCore`, and `ConnectPush` too when the app turns
the trait on. Use them only as your plugin's documentation describes.

### Option B: CocoaPods

CocoaPods trunk becomes read-only on 2 December 2026 and receives no later
versions of the Connect SDK pods. New versions are published to the Acoustic
spec repo, `https://github.com/go-acoustic/PodSpecs.git`, so list it at the top
of your `Podfile`.

Add the following to your `Podfile`:

```ruby
source 'https://github.com/go-acoustic/PodSpecs.git'
source 'https://cdn.cocoapods.org/'

platform :ios, '15.1'

target 'YourApp' do
  use_frameworks!
  pod 'AcousticConnectDebug', '>= 2.3.19'
  # For production: pod 'AcousticConnect', '>= 2.3.19'
end

# If using Notification Service Extension:
target 'YourNotificationServiceExtension' do
  use_frameworks!
  pod 'AcousticConnectDebug/PushExtensions', '>= 2.3.19'
end

# If using Notification Content Extension:
target 'YourNotificationContentExtension' do
  use_frameworks!
  pod 'AcousticConnectDebug/PushExtensions', '>= 2.3.19'
end
```

The pod without a subspec installs every module, like the `Connect` library.
The subspecs: `Core` (`ConnectCore`, with Tealeaf and EOCore), `Push`
(`ConnectPush` and `ConnectPushExtensions`, with `Core`), `PushExtensions`
(`ConnectPushExtensions` only, for the extensions) and `Umbrella` (`Connect`,
with `Core` and `Push`). For an app without Connect push, use
`pod 'AcousticConnectDebug/Core'` in the app target. With a version before
2.3.18, use the pod without a subspec in every target.

> **Pitfall:** In version 2.3.18, give the extension targets the same pod as
> the app target (the pod without a subspec, or `AcousticConnectDebug/Push`)
> instead of `AcousticConnectDebug/PushExtensions`. In that version,
> `AcousticConnectDebug/PushExtensions` in an extension fails the app build
> with "Multiple commands produce" for `ConnectPushExtensions.framework` when
> the app uses the pod without a subspec, `Push` or `Umbrella`. The extensions can still
> `import ConnectPushExtensions`. From version 2.3.19, use `PushExtensions` as
> above, in the extension targets only: named in the app target as well, it
> brings the error back.

Then run:

```bash
pod install
```

CocoaPods clones the Acoustic spec repo on the first `pod install` that lists
it. It does not refresh that clone on its own afterwards, so when you update to
a newer SDK version, run `pod install --repo-update` (or `pod repo update`
first).

> **Pitfall:** Keep the `cdn.cocoapods.org` line. Declaring any `source`
> disables the CocoaPods default, so without it your other pods stop resolving.
> CocoaPods combines the versions from both sources, so versions published
> before the trunk cutoff still resolve.

> **Pitfall:** After `pod install`, always open the `.xcworkspace` file, not the
> `.xcodeproj`. Opening the wrong file is a common source of "module not found"
> errors.

### Option C: Carthage

Create a `Cartfile` in your project root:

```
binary "https://raw.githubusercontent.com/go-acoustic/EOCore/master/EOCoreDebug.json" >= 2.3.273
binary "https://raw.githubusercontent.com/go-acoustic/Tealeaf/master/TealeafDebug.json" >= 10.6.288
binary "https://raw.githubusercontent.com/go-acoustic/Connect/master/ConnectDebug.json" >= 2.0.0
```

> **Note:** For production, replace the `Debug` variants:
> ```
> binary "https://raw.githubusercontent.com/go-acoustic/EOCore/master/EOCore.json" >= 2.3.273
> binary "https://raw.githubusercontent.com/go-acoustic/Tealeaf/master/Tealeaf.json" >= 10.6.288
> binary "https://raw.githubusercontent.com/go-acoustic/Connect/master/Connect.json" >= 2.0.0
> ```
> **Do not mix debug and release variants** — use one or the other, never both.

Then run:

```bash
carthage update --use-xcframeworks
```

This downloads the prebuilt xcframeworks into `Carthage/Build/`.

**Link the frameworks:**

1. In Xcode, select your target > **General** > **Frameworks, Libraries, and
   Embedded Content**
2. Click **+** and add from `Carthage/Build/`:
   - `Connect.xcframework`
   - `ConnectCore.xcframework`
   - `ConnectPush.xcframework`
   - `ConnectPushExtensions.xcframework`
   - `Tealeaf.xcframework`
   - `EOCore.xcframework`
3. Ensure each framework is set to **Embed & Sign**
4. From version 2.3.18: add `ConnectPushExtensions.xcframework` to your
   Notification Service Extension and Notification Content Extension targets,
   set to **Do Not Embed** (they use the copy the host app embeds). For earlier
   versions, see below.

From version 2.3.18, `ConnectDebug.json` downloads all four Connect
xcframeworks: `Connect`, `ConnectCore`, `ConnectPush` and
`ConnectPushExtensions`. Up to version 2.3.17, `Connect.xcframework` held the
whole SDK. From 2.3.18 it holds only the umbrella module, which re-exports the
other three, so an app that adds the xcframeworks by hand, with or without
Carthage, must also add `ConnectCore.xcframework`, `ConnectPush.xcframework`
and `ConnectPushExtensions.xcframework` from the release. With a version before
2.3.18, link `Connect`, `Tealeaf` and `EOCore` to the app and to the extensions.

> **Pitfall:** Carthage requires all six frameworks to be linked to the app.
> Unlike SPM and CocoaPods where you add a single dependency, Carthage exposes
> the individual xcframeworks. Missing any one of them will cause linker errors.

> **Pitfall:** If you see `"framework not found"` after running `carthage update`,
> ensure you are using the `--use-xcframeworks` flag. Without it, Carthage
> builds universal fat frameworks which are not compatible with modern Xcode.

### Verifying the installation

Create a Swift file with `import Connect` (or the module you added, such as
`import ConnectCore`) and build. If it compiles, the SDK is correctly linked.

```swift
import Connect
// If this builds, the SDK is installed correctly.
```

---

## 5. Configure App Groups

App Groups enable data sharing between your main app and the notification
extensions. This is required for:

- Rich push media downloads
- Push delivery tracking
- Shared push token storage

### 5.1 Enable in Xcode

For **each target** (main app, NSE, NCE):

1. Select the target in Xcode
2. Go to **Signing & Capabilities**
3. Click **+ Capability** > **App Groups**
4. Add the App Group identifier created in step 2.2

### 5.2 Verify consistency

The App Group identifier must be **exactly the same** string in:

- Xcode capability for each target
- Your `ConnectConfig` code (the `appGroupIdentifier` parameter)
- Your Notification Service Extension subclass
- Your Notification Content Extension subclass

> **Pitfall:** A typo or mismatch in the App Group identifier is the #1 cause
> of rich push not working. The SDK will not produce an error — rich media will
> simply not appear.

---

## 6. Configure entitlements

Xcode generates entitlements files automatically when you add capabilities. Verify
that each target's entitlements file contains the correct values.

### Main app entitlements

```xml
<key>aps-environment</key>
<string>development</string>
<key>com.apple.security.application-groups</key>
<array>
    <string>group.com.yourcompany.yourapp</string>
</array>
<key>keychain-access-groups</key>
<array>
    <string>$(AppIdentifierPrefix)com.yourcompany.yourapp</string>
</array>
```

### Extension entitlements (NSE and NCE)

```xml
<key>com.apple.security.application-groups</key>
<array>
    <string>group.com.yourcompany.yourapp</string>
</array>
<key>keychain-access-groups</key>
<array>
    <string>$(AppIdentifierPrefix)com.yourcompany.yourapp</string>
</array>
```

> **Note:** The `aps-environment` value is `development` for debug builds. Xcode
> automatically uses `production` for App Store and ad-hoc distribution builds.

---

## 7. Configure Info.plist

Add the following to your main app's `Info.plist` (or via Xcode's Info tab):

```xml
<key>UIBackgroundModes</key>
<array>
    <string>remote-notification</string>
</array>
```

This enables your app to receive silent push notifications in the background.

### Limit the links a push can open (optional)

A tapped push never opens a link with a `file`, `javascript`, `data`, `blob` or
`about` scheme, or a phone number (`openDialer`, or a `tel:` or `telprompt:` link) that contains
`*` or `#`. Any other link opens. To allow only your own links, list them under
`ConnectPushLinkAllowlist` in the main app's `Info.plist`:

```xml
<key>ConnectPushLinkAllowlist</key>
<array>
    <string>https://shop.example.com</string>
    <string>https://*.example.com</string>
    <string>myapp://</string>
</array>
```

An entry is a scheme and a host: `https://*.example.com` allows `example.com` and
its subdomains, and `myapp://` allows any link of that scheme. A port, path or user
info in an entry is ignored; an entry with no host left, such as `https:///shop`,
allows nothing. An item that is not a string is skipped; a key that is not an array,
or an array whose items are all not strings, allows no link. An empty array allows any
link. The list covers links only: a phone number from an `openDialer` action is refused when
it is blank, carries `*` or `#`, or does not percent-decode; the Android SDK does not check
it against the list either. A link the list
does not allow is not opened; the push still opens the app and sends its push
action signal. The Android SDK reads the same entries from its
`connect_push_link_allowlist` string array.

---

## 8. Initialize the SDK

The SDK should be initialized early in your app's lifecycle — ideally in
`AppDelegate.application(_:didFinishLaunchingWithOptions:)`.

### Choose a push mode

The SDK supports two push modes:

| Mode | Description | Best for |
|------|-------------|----------|
| **Manual** | Your app registers with APNs (`registerForRemoteNotifications()`), handles the token and the notification delegate, and forwards all callbacks to the SDK | Apps with existing push infrastructure or other push senders (your own backend, another push vendor), or when you need full control |
| **Automatic** | The SDK handles token registration and notification callbacks automatically. You still need to request notification permission (see step 9) | New apps with no existing push handling |

### Manual mode (recommended for understanding the full flow)

**AppDelegate.swift:**

```swift
import Connect
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // 1. Set up the notification delegate BEFORE enabling the SDK.
        //    Apple requires this to be done before this method returns.
        UNUserNotificationCenter.current().delegate = yourNotificationDelegate

        // 2. Enable the SDK with your configuration.
        ConnectSDK.shared.enable(
            with: ConnectConfig(
                appKey: "YOUR_APP_KEY",
                postURL: "YOUR_POST_URL",
                push: ConnectPushConfig(
                    mode: .manual,
                    appGroupIdentifier: "group.com.yourcompany.yourapp"
                )
            )
        )

        // 3. Register with APNs. In manual mode your app owns APNs registration, as it
        //    owns the rest of its push setup; the SDK registers again only when the device
        //    is already registered.
        application.registerForRemoteNotifications()
        return true
    }

    // 4. Forward the APNs device token to the SDK.
    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        try? ConnectSDK.shared.push.didRegisterWithToken(deviceToken)
    }

    // 5. Forward registration failures to the SDK.
    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        try? ConnectSDK.shared.push.didFailToRegisterWithError(error)
    }
}
```

**UNUserNotificationCenterDelegate:**

```swift
import Connect
import UserNotifications

class YourNotificationDelegate: NSObject, UNUserNotificationCenterDelegate {

    // Called when a notification arrives while the app is in the foreground.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Forward every notification. For a Connect push the SDK records a pushReceived
        // signal and returns true; for any other push it does nothing and returns false.
        let isConnect = (try? ConnectSDK.shared.push)?.handleWillPresent(notification) ?? false
        if isConnect {
            // Show a Connect push in the foreground as automatic mode does.
            completionHandler(ConnectPush.foregroundPresentationOptions)
        } else {
            // Your app's own handling and presentation of its other senders' pushes.
            completionHandler([.banner, .badge, .sound])
        }
    }

    // Called when the user taps a notification or action button.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        // Forward every response. For a Connect push the SDK runs the built-in action
        // (OPEN_URL, OPEN_DIALER, OPEN_APP), records the push action signal and returns true.
        // It returns false for any other push, and for a Connect tap with no action it knows.
        let handledBySDK = (try? ConnectSDK.shared.push)?.handle(response) ?? false
        if !handledBySDK {
            // Your app's own handling: other senders' pushes, and Connect taps the SDK left.
        }

        completionHandler()
    }
}
```

### Running Connect push alongside other push senders

In manual mode your app can keep receiving pushes from its own backend or another push
vendor. The SDK handles only Connect pushes and leaves every other push to your app:

- A push is a Connect push when its top-level `metadata` carries a `sendJobId` and a
  `contactId`. Every push sent by Acoustic Connect has them. Call
  `ConnectPush.isConnectNotification(userInfo)` to check a payload yourself; it is safe to
  call from any thread and from a Notification Service Extension.
- `handle(_:)` and `handleWillPresent(_:)` return `false` for any other push, so your app
  handles it. `handle(_:)` also returns `false` for a tap on a Connect push with no action the
  SDK knows (no action type, a type this SDK version does not know, or one of your own action
  buttons). Unlike `didReceive(_:)` and `didReceiveNotification(_:)`, they do not throw;
  outside manual mode they return `false`.
- The SDK records push received and push action signals, runs actions and adds rich media
  (Notification Service Extension) for Connect pushes only, in every push mode.
- `ConnectSDK.shared.push.setPassThrough(true)` makes the SDK treat every push, Connect's
  included, as another sender's, in every push mode: `isConnectNotification(_:)` and `handle(_:)`
  return `false`, and the SDK runs no action and records no signal. Your Notification Service
  Extension delivers every push as it came when its `appGroupIdentifier` matches the app's. It is
  off by default and kept across launches. Drive it, for example, from your own remote
  configuration to stop Connect push handling on devices already in the field without an app
  release.
- In every push mode, the SDK adds its notification categories to the ones your app
  registered, so your own action buttons keep working. Register your own categories with
  `ConnectSDK.shared.push.setNotificationCategories(_:)`, which writes yours and the
  Connect ones (the "Open URL" and "Call" buttons and rich content) at once, at any time
  after enabling push (before it, `ConnectSDK.shared.push` throws and nothing is
  registered).
  If your app calls `UNUserNotificationCenter`'s `setNotificationCategories` itself, do it
  before enabling push or right after it in the same method on the main thread, as the SDK
  reads the registered categories on the next turn of the main run loop. A later call can
  remove either set: call `registerNotificationCategories()` right after it to add the
  Connect ones back. Use one of the two ways: once `setNotificationCategories(_:)` has been
  used, the SDK keeps the set given there instead of reading the registered one.

### Automatic mode

Automatic mode requires significantly less code. The SDK installs a transparent
delegate proxy that handles token registration and notification callbacks.

```swift
func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
) -> Bool {
    ConnectSDK.shared.enable(
        with: ConnectConfig(
            appKey: "YOUR_APP_KEY",
            postURL: "YOUR_POST_URL",
            push: ConnectPushConfig(
                mode: .automatic,
                appGroupIdentifier: "group.com.yourcompany.yourapp"
            )
        )
    )
    return true
}

// No didRegisterForRemoteNotificationsWithDeviceToken needed.
// No UNUserNotificationCenterDelegate setup needed.
// The SDK handles token registration and notification callbacks automatically.
// You still need to request notification permission (see step 9).
```

> **Pitfall:** In automatic mode the SDK is `UNUserNotificationCenter.current().delegate`.
> If your app sets its own delegate before `enable()`, the SDK keeps it, forwards pushes
> from other senders and taps on Connect pushes with no action the SDK knows to it,
> restores it when push is disabled, and logs a warning. If your app sets it after
> `enable()`, the SDK's proxy is overwritten and push signals are not tracked. Use manual
> mode to keep full control of your own delegate.

### SwiftUI apps

If your app uses SwiftUI's `@main App` struct, use `@UIApplicationDelegateAdaptor`
to bridge to an `AppDelegate`:

```swift
import SwiftUI

@main
struct YourApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
```

> **Pitfall:** Do not initialize the SDK in a SwiftUI `.onAppear` or `.task`
> modifier. The SDK must be initialized in
> `didFinishLaunchingWithOptions` so the notification delegate is set before
> iOS delivers any pending notification from a cold-start tap.

---

## 9. Request notification authorization

Regardless of push mode, your app must request notification permission from the
user. Push registration only happens after the user grants it. Request
authorization at an appropriate point in your app's UX.

### Manual mode

In manual mode, forward the authorization result to the SDK so it can send a
`pushRegistration` signal to the Acoustic backend:

```swift
func requestNotificationPermission() async {
    do {
        let granted = try await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .badge, .sound])
        try await ConnectSDK.shared.push.didReceiveAuthorization(
            granted: granted, error: nil
        )
    } catch {
        try? await ConnectSDK.shared.push.didReceiveAuthorization(
            granted: false, error: error
        )
    }
}
```

### Automatic mode

In automatic mode, the SDK intercepts the authorization result automatically —
you only need to trigger the system prompt:

```swift
func requestNotificationPermission() async {
    _ = try? await UNUserNotificationCenter.current()
        .requestAuthorization(options: [.alert, .badge, .sound])
}
```

> **Pitfall:** iOS only shows the system permission dialog **once**. If the user
> denies it, subsequent calls to `requestAuthorization` return immediately with
> `granted: false`. The only way for the user to re-enable notifications is
> through Settings. Design your UX accordingly — don't request permission on
> first launch without context.

---

## 10. Analytics configuration

The SDK captures user interactions, screen visits, and screenshots
**automatically** with no additional setup. When no `ConnectLayoutConfig.json`
file is present in your app bundle, the SDK uses its built-in `basicAnalytics`
layout which enables sensible defaults for all screens:

- **User events** — taps, swipes, text changes captured on every screen
- **Screen transitions** — recorded automatically
- **Screenshots** — taken on screen transitions for session replay
- **Default masking** — digits masked as `9`, letters as `x`/`X`, symbols as `#`

This means analytics work out of the box with a minimal `ConnectConfig` — no
layout file or additional configuration needed.

### Click events on UIKit buttons

By default a tap on a UIKit `UIButton` (target-action or `UIAction`) is captured
as a gesture (message type 11) only, with no click event (type 4): the SDK's
default advanced setting `button:click` is `0`. SwiftUI buttons post their click
(`canvas:click` is on by default). To capture UIKit button clicks, turn the
setting on when you enable the SDK:

```swift
ConnectSDK.shared.enable(
    with: ConnectConfig(
        appKey: "YOUR_APP_KEY",
        postURL: "YOUR_POST_URL",
        advanced: [ConnectConfig.AdvancedKey("button:click"): 1]
    )
)
```

Taps on tab-bar items, iOS 26 included, are button clicks too: they post a click
only with `button:click` on.

### Customising analytics per screen

If you need per-screen control (e.g., disabling capture on a settings screen, or
adding custom masking rules for sensitive fields), add a
`ConnectLayoutConfig.json` file to your app's main bundle:

```json
{
    "AutoLayout": {
        "GlobalScreenSettings": {
            "ScreenChange": true,
            "ScreenShot": true,
            "CaptureUserEvents": true,
            "CaptureScreenVisits": true,
            "CaptureLayoutOn": 2,
            "CaptureScreenshotOn": 2,
            "Masking": {
                "HasMasking": true,
                "HasCustomMask": true,
                "Sensitive": {
                    "capitalCaseAlphabet": "X",
                    "number": "9",
                    "smallCaseAlphabet": "x",
                    "symbol": "#"
                },
                "MaskIdList": [],
                "MaskValueList": []
            }
        },
        "MySettingsViewController": {
            "CaptureUserEvents": false,
            "ScreenShot": false
        }
    }
}
```

When the file is present, the SDK uses it instead of the built-in defaults.
Per-screen entries override `GlobalScreenSettings` for matching view controllers.

### Masking SwiftUI text in screenshots

Text fields, secure fields and UIKit labels are checked against every masking
rule. SwiftUI draws static text without a `UIView`, so the rules reach it only
where you mark it:

- **A fixed sensitive view** (for example a card-number row): give it an
  identifier with `connectIdentifier(_:)` and list that identifier in
  `MaskAccessibilityIdList`. It is always covered in screenshots.
- **A value your app shows at runtime** (for example an email address from your
  backend): mark the `Text` with `connectMaskable()`. It is covered when its text
  matches `MaskValueList`.

```swift
Text("Signed in as \(user.email)")
    .connectMaskable()

Button("Send to \(user.email)", action: send)
    .connectMaskable(user.email)   // views other than Text: pass the value

ConnectText(user.email)            // a Text that is always checked
```

`connectMaskable()` reads the text from the `Text`: a plain string, a localized
key with its interpolated values (the key as written, not the translation), an
attributed string, or a concatenation of these. The rules are checked against the
text as shown (values filled in, markdown removed) and against each value. An
interpolated value with a formatter is checked as the formatter shows it, a number
without one as its specifier shows it and as its digits. Text it cannot read, such as `Text(date, style:)` or
`Text(number, format:)`, is always covered while `MaskValueList` has a rule.
SwiftUI text you do not mark is never matched against `MaskValueList`. SwiftUI
static text is not part of screen layouts; these modifiers change screenshots only.
They place an invisible UIKit view behind the marked view, which SwiftUI does not
draw inside `drawingGroup()`, `ImageRenderer` or a widget: do not mark text there.

### Explicit programmatic layout

You can also pass the layout configuration directly in code:

```swift
ConnectSDK.shared.enable(
    with: ConnectConfig(
        appKey: "YOUR_APP_KEY",
        postURL: "YOUR_POST_URL",
        push: pushConfig,
        layout: .basicAnalytics   // same as the default when no file is present
    )
)
```

Or provide a fully custom layout dictionary:

```swift
ConnectSDK.shared.enable(
    with: ConnectConfig(
        appKey: "YOUR_APP_KEY",
        postURL: "YOUR_POST_URL",
        push: pushConfig,
        layout: ConnectConfig.Layout(autoLayout: [
            "GlobalScreenSettings": [
                "ScreenChange": true,
                "ScreenShot": true,
                "CaptureUserEvents": true,
                "CaptureScreenVisits": true,
                "CaptureLayoutOn": 2,
                "CaptureScreenshotOn": 2
            ]
        ])
    )
)
```

---

## 11. Add the Notification Service Extension

The Notification Service Extension (NSE) enables:

- **Rich push** — downloading and attaching images to notifications
- **Delivery tracking** — recording that a push was delivered to the device

### 11.1 Create the extension target

1. In Xcode, go to **File** > **New** > **Target...**
2. Select **Notification Service Extension**
3. Name it (e.g., `NotificationServiceExtension`)
4. Ensure the **Embed in Application** dropdown shows your main app
5. Click **Finish**

### 11.2 Add the SDK dependency

- **SPM:** Add the **ConnectPushExtensions** library of the Connect package to
  the NSE target
- **CocoaPods:** Add `pod 'AcousticConnectDebug/PushExtensions'` (or
  `AcousticConnect/PushExtensions`) to the NSE target in your Podfile. In
  version 2.3.18, add the app target's pod instead (see the pitfall in Option B)
- **Carthage:** Link `ConnectPushExtensions.xcframework` to the NSE target (set
  to **Do Not Embed**)

With a version before 2.3.18, add the **Connect** library, the pod without a
subspec, or the `Connect`, `Tealeaf` and `EOCore` xcframeworks instead, and
`import Connect` in the code below.

### 11.3 Implement the extension

Replace the generated `NotificationService.swift` with:

```swift
import ConnectPushExtensions

final class NotificationService: ConnectNotificationService, @unchecked Sendable {
    override var appGroupIdentifier: String? {
        "group.com.yourcompany.yourapp"  // Must match your main app
    }
}
```

That's it. The base class handles media download, attachment, and delivery
tracking.

If your extension also changes your other senders' pushes, keep your own
`UNNotificationServiceExtension` and hand each push to a
`ConnectNotificationServiceHandler` first. It takes a Connect push, calls the content
handler and returns `true`; for any other push, and for every push while pass-through is
on (when its `appGroupIdentifier` matches the app's), it returns `false` without calling it:

```swift
import ConnectPushExtensions
import UserNotifications

final class NotificationService: UNNotificationServiceExtension {
    private let connect = ConnectNotificationServiceHandler(appGroupIdentifier: "group.com.yourcompany.yourapp")

    override func didReceive(
        _ request: UNNotificationRequest,
        withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void
    ) {
        if connect.didReceive(request, withContentHandler: contentHandler) { return }
        contentHandler(request.content)  // your own handling
    }

    override func serviceExtensionTimeWillExpire() {
        if connect.serviceExtensionTimeWillExpire() { return }
        // your own expiry handling
    }
}
```

### 11.4 Configure Info.plist

The generated `Info.plist` should already be correct. Verify it contains:

```xml
<key>NSExtension</key>
<dict>
    <key>NSExtensionPointIdentifier</key>
    <string>com.apple.usernotifications.service</string>
    <key>NSExtensionPrincipalClass</key>
    <string>$(PRODUCT_MODULE_NAME).NotificationService</string>
</dict>
```

> **Pitfall:** If `NSExtensionPrincipalClass` names the SDK's class itself
> rather than your subclass, use `ConnectPushExtensions.ConnectNotificationService`.
> From version 2.3.18 the SDK's Swift classes carry the module they live in, so
> `Connect.ConnectNotificationService` no longer exists. The same applies to
> class names stored or looked up with `NSStringFromClass` or
> `NSClassFromString`.

> **Pitfall:** The NSE has a **30-second time limit** for processing. If the
> image download takes too long, iOS will display the notification without the
> attachment. The SDK handles this timeout gracefully.

---

## 12. Add the Notification Content Extension

The Notification Content Extension (NCE) provides custom UI for expanded
notifications (long-press on the notification).

### 12.1 Create the extension target

1. In Xcode, go to **File** > **New** > **Target...**
2. Select **Notification Content Extension**
3. Name it (e.g., `NotificationContentExtension`)
4. Click **Finish**

### 12.2 Add the SDK dependency

Same as step 11.2 — add the ConnectPushExtensions library (or the
`PushExtensions` subspec, or `ConnectPushExtensions.xcframework`) to this
target.

### 12.3 Implement the extension

Replace the generated `NotificationViewController.swift` with:

```swift
import ConnectPushExtensions

final class NotificationViewController: ConnectNotificationContentExtension {
    override var appGroupIdentifier: String? {
        "group.com.yourcompany.yourapp"  // Must match your main app
    }
}
```

If your extension also shows your other senders' pushes, keep your own view controller
and hand each notification to a `ConnectNotificationContentHandler` first. For a Connect
push it adds Connect's expanded view as a child that fills your view and returns `true`,
and gives your view controller the `preferredContentSize` Connect's view sets (it sets one for
every Connect push it shows). For another sender's push it removes that view and returns
`false`; set your own `preferredContentSize` then. Pass-through does not change how a Connect
push is shown, as with `ConnectNotificationContentExtension`. List `ACOUSTIC_RICH_NOTIFICATION` in
`UNNotificationExtensionCategory` next to your own categories:

```swift
import ConnectPushExtensions
import UIKit
import UserNotifications
import UserNotificationsUI

final class NotificationViewController: UIViewController, UNNotificationContentExtension {
    private let connect = ConnectNotificationContentHandler(appGroupIdentifier: "group.com.yourcompany.yourapp")

    func didReceive(_ notification: UNNotification) {
        if connect.didReceive(notification, in: self) { return }
        // your own view for other senders' pushes
    }
}
```

### 12.4 Configure Info.plist

Update the NCE's `Info.plist` to register for the Acoustic notification
categories:

```xml
<key>NSExtension</key>
<dict>
    <key>NSExtensionAttributes</key>
    <dict>
        <key>UNNotificationExtensionCategory</key>
        <array>
            <string>ACOUSTIC_RICH_NOTIFICATION</string>
        </array>
        <key>UNNotificationExtensionDefaultContentHidden</key>
        <false/>
        <key>UNNotificationExtensionInitialContentSizeRatio</key>
        <real>1</real>
    </dict>
    <key>NSExtensionPointIdentifier</key>
    <string>com.apple.usernotifications.content</string>
    <key>NSExtensionPrincipalClass</key>
    <string>$(PRODUCT_MODULE_NAME).NotificationViewController</string>
</dict>
```

> **Pitfall:** If `NSExtensionPrincipalClass` names the SDK's class itself
> rather than your subclass, use
> `ConnectPushExtensions.ConnectNotificationContentExtension`, not
> `Connect.ConnectNotificationContentExtension` (see step 11.4).

### 12.5 Delete the storyboard

Xcode generates a `MainInterface.storyboard` for the NCE. The SDK's base class
handles all UI programmatically, so you should **delete** this storyboard file
and **remove** the `NSExtensionMainStoryboard` key from the Info.plist if
present.

---

## 13. Testing

### 13.1 Simulator testing with .apns files

You can test push notifications in the simulator using `.apns` payload files.
See the [TestPayloads](../TestPayloads/) directory for examples.

To send a test notification, drag an `.apns` file onto the running simulator.

The `.apns` file must include a `Simulator Target Bundle` key matching your app's
bundle identifier. A payload without a `metadata` object with `sendJobId` and
`contactId`, like the one below, is shown by iOS but treated as another sender's push:
the SDK records no signals and runs no action for it. The payloads in 13.2 and 13.3 are
Connect pushes.

```json
{
    "Simulator Target Bundle": "com.yourcompany.yourapp",
    "aps": {
        "alert": {
            "title": "Test notification",
            "body": "This is a test push notification."
        },
        "sound": "default"
    }
}
```

### 13.2 Rich push payload

To test rich push (images), include `mutable-content` in the payload:

```json
{
    "Simulator Target Bundle": "com.yourcompany.yourapp",
    "aps": {
        "alert": {
            "title": "Rich notification",
            "body": "This notification includes an image."
        },
        "mutable-content": 1,
        "sound": "default"
    },
    "metadata": {
        "contactId": "test-contact",
        "sendJobId": "test-send-job",
        "testSend": true
    },
    "data": {
        "notification": {
            "expandedImage": "https://example.com/image.jpg",
            "expandedBody": "Extended content shown in the expanded view."
        }
    }
}
```

> **Note:** `mutable-content: 1` tells iOS to pass the notification through
> your Notification Service Extension before displaying it. Without this flag,
> the NSE will not be invoked and no image will be attached.

### 13.3 Actionable notifications

To test action buttons:

```json
{
    "Simulator Target Bundle": "com.yourcompany.yourapp",
    "aps": {
        "alert": {
            "title": "New offer",
            "body": "Tap to view or use the action buttons."
        },
        "sound": "default"
    },
    "metadata": {
        "contactId": "test-contact",
        "sendJobId": "test-send-job",
        "testSend": true
    },
    "data": {
        "action": {
            "type": "OPEN_URL",
            "url": "https://example.com/offer",
            "label": "View offer"
        }
    }
}
```

### 13.4 Device testing

Push notifications require a real device for full end-to-end testing. The
simulator supports basic `.apns` file delivery but cannot receive real remote
push notifications.

To test on a device:
1. Build and run on a physical device
2. Grant notification permission when prompted
3. Send a test push from the Acoustic Connect dashboard
4. Verify the notification appears and actions work correctly

---

## 14. Troubleshooting

### SDK fails to initialize (legacy file-based configuration)

**Symptom:** Console shows messages like `failed to enable` or
`bundle not found in main bundle`.

**Cause:** If your project uses file-based SDK configuration (configuration
bundle files), those files must be present in the main app target's **Copy
Bundle Resources** build phase. This does not apply to new integrations using
`ConnectConfig` programmatic setup.

**Fix:** Verify the configuration bundles are included in your target's build
phases and contain valid values.

---

### "Module 'Connect' not found" build error

**Cause:** The SDK is not linked to the target that's importing it.

**Fix (SPM):** In project settings > Package Dependencies, verify the Connect
library is added to the correct target. For extension targets, you may need to
add it manually via the target's **Frameworks, Libraries, and Embedded
Content** section.

The module a target can import is the one it links: `Connect` with the Connect
library, `ConnectCore` with ConnectCore, `ConnectPushExtensions` with
ConnectPushExtensions. An extension that links only ConnectPushExtensions
reports this error for `import Connect`; import `ConnectPushExtensions` there.

**Fix (CocoaPods):** Ensure the pod is listed under the correct target in your
`Podfile`, run `pod install`, and open the `.xcworkspace` (not `.xcodeproj`).

---

### CocoaPods cannot find a newer SDK version

**Symptom:** `pod install` or `pod update` reports that no version of
`AcousticConnect` or `AcousticConnectDebug` matches, or never moves past an
older version, although a newer SDK version has been released.

**Cause:** CocoaPods trunk receives no Connect SDK versions after
2 December 2026. Newer versions are only in the Acoustic spec repo.

**Fix:** Add `source 'https://github.com/go-acoustic/PodSpecs.git'` and
`source 'https://cdn.cocoapods.org/'` at the top of your `Podfile`, then run
`pod install --repo-update`.

---

### Push token not received

**Symptom:** `didRegisterForRemoteNotificationsWithDeviceToken` is never called.

**Possible causes:**
1. Manual mode: the app never calls `UIApplication.shared.registerForRemoteNotifications()`.
   The SDK registers with APNs in automatic mode only.
2. Running on the simulator (tokens are not available on simulator in most
   configurations)
3. The user denied notification permission
4. `remote-notification` is not in `UIBackgroundModes` in Info.plist
5. The app's bundle ID doesn't match any App ID with Push Notifications enabled
   in the Apple Developer portal

---

### Rich push images not showing

**Symptom:** Notifications arrive but without images.

**Checklist:**
1. Is `mutable-content: 1` present in the push payload?
2. Is the Notification Service Extension target included in the app?
3. Does the NSE's `appGroupIdentifier` exactly match the main app's?
4. Is the ConnectPushExtensions library (or the Connect library) linked to the
   NSE target?
5. Is the image URL an `https` link, reachable, and no larger than 10 MB? The
   extension does not load images over `http` or from any other scheme, and
   stops a download once it passes 10 MB.
6. Check the NSE's console output for download errors (in Xcode, attach to the
   NSE process)

---

### Notification actions not working

**Symptom:** Tapping a notification action button does nothing.

**Checklist:**
1. Is the Notification Content Extension configured with matching categories in
   its Info.plist?
2. In manual mode, are you forwarding `didReceive(response:)` to the SDK?
3. Is the link allowed? A link with a `file`, `javascript`, `data`, `blob` or
   `about` scheme, a phone number with `*` or `#`, or a link missing from the
   app's `ConnectPushLinkAllowlist` is not opened.

---

### Duplicate notifications in foreground

**Symptom:** Notification appears as both a banner and an in-app alert.

**Cause:** Using automatic mode and setting your own `UNUserNotificationCenterDelegate`
after `enable()`, which replaces the SDK's, or showing Connect pushes in the app as well.

**Fix:** Set your delegate before `enable()`, so the SDK keeps it for other senders'
pushes, or use manual mode and pass Connect pushes to `handle(_:)` and
`handleWillPresent(_:)`.

---

### Push signals not appearing in Acoustic dashboard

**Symptom:** Notifications work on the device but the Acoustic Connect dashboard
shows no push engagement data.

**Checklist:**
1. Is the `appKey` correct and matching the dashboard configuration?
2. Is the `postURL` pointing to the correct collector endpoint?
3. In manual mode, are you calling `didReceiveAuthorization(granted:error:)`
   after requesting permission?
4. In manual mode, are you forwarding the device token via
   `didRegisterWithToken(_:)`?
5. In manual mode, are you forwarding notification responses via
   `handle(_:)` and `handleWillPresent(_:)` (or `didReceive(_:)` and
   `didReceiveNotification(_:)`)?
6. Does the push carry a `metadata` object with `sendJobId` and `contactId`? The SDK
   records signals only for such pushes; a hand-made test payload without them is
   treated as another sender's push.
6. Check the Xcode console for SDK debug logs by adding these environment
   variables in your scheme (**Product** > **Scheme** > **Edit Scheme** >
   **Run** > **Arguments** > **Environment Variables**):
   - `CONNECT_DEBUG=1`
   - `TLF_DEBUG=1`
   - `EODebug=1`

---

### Extension crashes on launch

**Symptom:** NSE or NCE crashes immediately.

**Common causes:**
1. Missing SDK dependency — the extension target needs the ConnectPushExtensions
   library (or the Connect library) linked
2. Wrong principal class name in Info.plist — must be
   `$(PRODUCT_MODULE_NAME).YourClassName`, or
   `ConnectPushExtensions.ConnectNotificationService` /
   `ConnectPushExtensions.ConnectNotificationContentExtension` when it names the
   SDK's class itself (from version 2.3.18, not `Connect.…`)
3. Missing App Group entitlement on the extension target
4. Extension deployment target is higher than the device OS version

---

## Quick reference: integration checklist

Use this checklist to verify your integration is complete:

- [ ] Apple Developer portal: App ID with Push Notifications enabled
- [ ] Apple Developer portal: APNs authentication key (.p8) created
- [ ] Apple Developer portal: App Group created and assigned to all targets
- [ ] Acoustic Connect: APNs key uploaded with Key ID, Team ID, and Bundle ID
- [ ] Xcode: SDK added via SPM, CocoaPods, or Carthage to all targets: Connect (or ConnectCore / ConnectPush) to the app; ConnectPushExtensions to the extensions (CocoaPods: `/PushExtensions`; in 2.3.18 the app's pod)
- [ ] CocoaPods only: `Podfile` lists the `go-acoustic/PodSpecs` source and the CocoaPods CDN
- [ ] Xcode: App Groups capability enabled on all targets with matching identifier
- [ ] Xcode: Push Notifications capability enabled on main app target
- [ ] Xcode: `remote-notification` background mode in Info.plist
- [ ] Code: SDK initialized in `didFinishLaunchingWithOptions`
- [ ] Code: Notification authorization requested and result forwarded to SDK
- [ ] Code: (Manual mode) `registerForRemoteNotifications()` called by the app, and token forwarding in AppDelegate
- [ ] Code: (Manual mode) UNUserNotificationCenterDelegate forwarding to SDK
- [ ] Code: Notification Service Extension with correct App Group
- [ ] Code: Notification Content Extension with correct App Group and categories
- [ ] Test: Push received on device with correct content
- [ ] Test: Rich push displays image
- [ ] Test: Action buttons work (OPEN_URL, OPEN_APP, OPEN_DIALER)
- [ ] Test: Push signals appear in Acoustic Connect dashboard
