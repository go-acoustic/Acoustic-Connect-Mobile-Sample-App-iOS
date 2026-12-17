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
import UIKit
import UserNotifications

@MainActor
final class NotificationDelegate: NSObject, @preconcurrency UNUserNotificationCenterDelegate {

    // MARK: - Callbacks

    /// Invoked when a notification is delivered while the app is in the foreground.
    ///
    /// - Parameter notification: The notification that was delivered.
    var onForegroundNotificationReceived: ((UNNotification) -> Void)?

    /// Invoked when the user interacts with an Acoustic notification (banner tap or action button).
    ///
    /// - Parameters:
    ///   - actionType: The resolved action type string (e.g. `"OPEN_URL"`, `"OPEN_DIALER"`, `"OPEN_APP"`).
    ///   - notification: The notification that was interacted with.
    var onActionReceived: ((String, UNNotification) -> Void)?

    // MARK: - Debug helpers

    private func logPayload(_ userInfo: [AnyHashable: Any], event: String) {
        guard let data = try? JSONSerialization.data(withJSONObject: userInfo, options: .prettyPrinted),
              let json = String(data: data, encoding: .utf8) else {
            print("[ConnectSample] \(event) — payload (non-JSON): \(userInfo)")
            return
        }
        print("[ConnectSample] \(event) payload:\n\(json)")
    }

    // MARK: - UNUserNotificationCenterDelegate

    /// Called when a notification is delivered while the app is in the foreground.
    ///
    /// Hands every notification to the Connect SDK with `handleWillPresent(_:)`: a Connect push
    /// records a `pushReceived` signal, a push from another sender is the app's to handle (here it
    /// is only logged and shown). Then fires `onForegroundNotificationReceived` to update the UI.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        logPayload(notification.request.content.userInfo, event: "willPresent")
        let isConnect = (try? ConnectSDK.shared.push)?.handleWillPresent(notification) ?? false
        if !isConnect {
            print("[ConnectSample] willPresent — another sender's push: the app handles it")
        }
        onForegroundNotificationReceived?(notification)
        // A Connect push is shown as automatic mode shows it; here the app shows its other
        // senders' pushes the same way.
        completionHandler(ConnectPush.foregroundPresentationOptions)
    }

    /// Called when the user interacts with a delivered notification (taps the banner or an action button).
    ///
    /// Hands every response to the Connect SDK with `handle(_:)`, which runs the built-in action
    /// (`OPEN_URL`, `OPEN_DIALER`) of a Connect push and returns `false` for a push from another
    /// sender, or a Connect tap with no action the SDK knows, which the app handles. The sample
    /// then fires `onActionReceived` for a Connect push.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        logPayload(response.notification.request.content.userInfo, event: "didReceive(response:)")
        let push = try? ConnectSDK.shared.push
        let handledBySDK = push?.handle(response) ?? false
        let isConnect = push != nil && ConnectPush.isConnectNotification(response.notification.request.content.userInfo)
        if !handledBySDK {
            print(isConnect
                ? "[ConnectSample] didReceive(response:) — Connect push the SDK did not take: the app handles it"
                : "[ConnectSample] didReceive(response:) — another sender's push: the app handles it")
            // NSLog, not print: it reaches the unified log, which UI tests read to see the tapped action.
            NSLog("[ConnectSample] didReceive(response:) — action %@", response.actionIdentifier)
        }

        if isConnect, response.actionIdentifier != UNNotificationDismissActionIdentifier {
            let userInfo = response.notification.request.content.userInfo
            let actionType: String?
            if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
                let data = userInfo["data"] as? [String: Any]
                let action = data?["action"] as? [String: Any]
                actionType = action?["type"] as? String
            } else {
                actionType = response.actionIdentifier
            }
            if let type = actionType {
                onActionReceived?(type, response.notification)
            }
        }

        completionHandler()
    }
}
