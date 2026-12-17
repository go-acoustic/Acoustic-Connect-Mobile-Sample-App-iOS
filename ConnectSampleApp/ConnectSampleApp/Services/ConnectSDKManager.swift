//
// Copyright (C) 2026 Acoustic, L.P. All rights reserved.
//
// Licensed under the Acoustic License (the "License"); you may not use
// this file except in compliance with the License. You may obtain a copy
// at https://www.acoustic.com/licenses/acoustic-license
//
// Sample app provided "as is", without warranty of any kind.
//

import Connect
import Combine
import UIKit
import UserNotifications

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
// MARK: - Configuration
//
// Replace these values with your Acoustic Connect credentials before running.
// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

private enum ConnectConfiguration {

    /// Your Acoustic Connect application key.
    static let appKey = "YOUR_APP_KEY"

    /// Your Acoustic Connect collector endpoint URL.
    static let postURL = "YOUR_POST_URL"

    /// The App Group shared between the main app and notification extensions.
    /// Must match the App Group configured in your Apple Developer portal.
    static let appGroup = "YOUR_APP_GROUP"
}

// ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

/// Manages Connect SDK lifecycle and state for the sample app.
@MainActor
final class ConnectSDKManager: ObservableObject {

    // MARK: - Shared instance

    static let shared = ConnectSDKManager()

    // MARK: - Private

    private let notificationDelegate = NotificationDelegate()

    /// How the SDK was started, so ``reenable()`` can start it the same way.
    private enum StartMode {
        case push
        case analyticsOnly
    }

    private var startMode: StartMode?

    // MARK: - Observable state

    /// The current UNAuthorizationStatus for push notifications.
    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    // MARK: - Init

    private init() {
        Task { await self.refreshAuthorizationStatus() }
    }

    // MARK: - SDK startup

    /// Enables the Connect SDK. Call once from `AppDelegate.didFinishLaunchingWithOptions`.
    func start() {
        startMode = .push

        // ┌──────────────────────────────────────────────────────────────────┐
        // │  Manual mode (default)                                          │
        // │                                                                 │
        // │  Your app handles push registration and forwards callbacks to   │
        // │  the SDK. This gives you full control over                      │
        // │  UNUserNotificationCenterDelegate.                              │
        // │                                                                 │
        // │  Register with APNs yourself after enable() — the SDK does not  │
        // │  in manual mode: registerForRemoteNotifications() below.        │
        // │                                                                 │
        // │  Required AppDelegate methods:                                  │
        // │  • didRegisterForRemoteNotificationsWithDeviceToken             │
        // │  • didFailToRegisterForRemoteNotificationsWithError             │
        // │                                                                 │
        // │  Required UNUserNotificationCenterDelegate setup:               │
        // │  • Set your delegate before enable() returns                    │
        // │  • Forward notifications to ConnectSDK.shared.push             │
        // └──────────────────────────────────────────────────────────────────┘
        let pushConfig = ConnectPushConfig(
            mode: .manual,
            appGroupIdentifier: ConnectConfiguration.appGroup
        )

        // Set up the notification delegate before enabling the SDK.
        // In manual mode, the app is responsible for handling notification
        // callbacks and forwarding them to ConnectSDK.
        // See NotificationDelegate.swift for the implementation.
        UNUserNotificationCenter.current().delegate = notificationDelegate

        // ┌──────────────────────────────────────────────────────────────────┐
        // │  Automatic mode (alternative)                                   │
        // │                                                                 │
        // │  The SDK manages the full push lifecycle — no AppDelegate       │
        // │  token forwarding or notification delegate setup needed.        │
        // │                                                                 │
        // │  To switch to automatic mode:                                   │
        // │  1. Replace the pushConfig above with:                          │
        // │     let pushConfig = ConnectPushConfig(                         │
        // │         mode: .automatic,                                       │
        // │         appGroupIdentifier: ConnectConfiguration.appGroup       │
        // │     )                                                           │
        // │  2. Remove the UNUserNotificationCenter.delegate line above     │
        // │     and the registerForRemoteNotifications() call below         │
        // │  3. In AppDelegate, you can remove:                             │
        // │     • didRegisterForRemoteNotificationsWithDeviceToken          │
        // │     • didFailToRegisterForRemoteNotificationsWithError          │
        // └──────────────────────────────────────────────────────────────────┘

        // An automated test can start the sample under another SDK configuration
        // with the launch argument `-connectProfile <name>`; with none, `profile`
        // leaves the configuration below as it is. See ConnectProfile.swift.
        let profile = ConnectProfile.current

        ConnectSDK.shared.enable(
            with: ConnectConfig(
                appKey: ConnectConfiguration.appKey,
                postURL: ConnectConfiguration.postURL,
                push: pushConfig,
                layout: profile.layout,
                advanced: profile.advanced(over: ConnectSDKManager.sampleAdvancedConfig)
            )
        )

        try? ConnectSDK.shared.push.setNotificationCategories([
            UNNotificationCategory(
                identifier: "APP_REMINDER",
                actions: [UNNotificationAction(identifier: "APP_REMIND_LATER", title: "Remind me later")],
                intentIdentifiers: []
            )
        ])

        // Manual mode: the app registers with APNs and forwards the token from AppDelegate.
        UIApplication.shared.registerForRemoteNotifications()
    }

    /// Enables the Connect SDK with behaviour capture only, leaving push off.
    ///
    /// Used by the UIKit sample, which ships without push entitlements or
    /// notification extensions. `push` defaults to `.off`, so an analytics-only
    /// host needs no push configuration at all.
    ///
    /// Goes through `enable(with:)` rather than `enable(appKey:postURL:)`
    /// because only the `ConnectConfig` overload applies `layout`, whose
    /// default reads `ConnectLayoutConfig.json` from the app bundle — the file
    /// that carries the samples' masking rules.
    func startAnalyticsOnly() {
        startMode = .analyticsOnly
        let profile = ConnectProfile.current
        ConnectSDK.shared.enable(
            with: ConnectConfig(
                appKey: ConnectConfiguration.appKey,
                postURL: ConnectConfiguration.postURL,
                layout: profile.layout,
                advanced: profile.advanced(over: ConnectSDKManager.sampleAdvancedConfig)
            )
        )
    }

    /// Advanced settings both samples start with.
    ///
    /// `button:click` is 0 in the SDK's default `ConnectAdvancedConfig.json`, so a tap
    /// on a UIKit `UIButton` (target-action or `UIAction`) posts only a gesture (type 11)
    /// and no click (type 4). SwiftUI buttons are captured as `canvas:click`, which is
    /// on by default. The samples turn `button:click` on so a UIKit button posts its
    /// click like a SwiftUI one; an app that wants UIKit clicks must do the same.
    static let sampleAdvancedConfig: [ConnectConfig.AdvancedKey: Any] = [
        ConnectConfig.AdvancedKey("button:click"): 1
    ]

    /// Enables the SDK again after `ConnectSDK.shared.disable()`, the same way
    /// it was first started.
    ///
    /// `enable` takes the credentials every time, so re-enabling means
    /// repeating the launch call; this keeps the runtime capture-control card
    /// from needing to know which sample it is running in. Does nothing if the
    /// SDK was never started.
    func reenable() {
        switch startMode {
        case .push: start()
        case .analyticsOnly: startAnalyticsOnly()
        case nil: break
        }
    }

    // MARK: - Authorization

    /// Requests push notification authorization from the user.
    func requestAuthorization() async {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
            try await ConnectSDK.shared.push.didReceiveAuthorization(granted: granted, error: nil)
        } catch {
            try? await ConnectSDK.shared.push.didReceiveAuthorization(granted: false, error: error)
        }
        await refreshAuthorizationStatus()
    }

    /// Refreshes ``authorizationStatus`` by querying `UNUserNotificationCenter`.
    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    // MARK: - Token

    /// Forwards the APNs device token to the Connect SDK.
    ///
    /// Call from `AppDelegate.didRegisterForRemoteNotificationsWithDeviceToken`.
    /// Only needed in **manual** push mode — in automatic mode the SDK
    /// intercepts the token callback via a transparent proxy.
    nonisolated func didReceiveToken(_ token: Data) {
        Task { @MainActor in
            do {
                try ConnectSDK.shared.push.didRegisterWithToken(token)
            } catch {
                assertionFailure("[ConnectSample] Push not enabled — token not sent to SDK")
            }
        }
    }
}
