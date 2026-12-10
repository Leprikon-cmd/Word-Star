//
//  Word_StarApp.swift
//  Word Star
//
//  Created by Евгений Зотчик on 28.05.2025.
//

import SwiftUI

@main
struct Word_StarApp: App {
    init() {
        #if DEBUG
        _ = AtlasDebugCampaignReset.applyIfRequested(arguments: ProcessInfo.processInfo.arguments)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--atlas-ui-test") {
                AtlasDebugHarness(arguments: ProcessInfo.processInfo.arguments)
            } else {
                ContentView()
            }
            #else
            ContentView()
            #endif
        }
    }
}
