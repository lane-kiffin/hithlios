//
//  LiveActivityWidgetBundle.swift
//  LiveActivityWidget
//
//  Created by Henry Touma on 12/11/25.
//

import WidgetKit
import SwiftUI

@main
struct LiveActivityWidgetBundle: WidgetBundle {
    var body: some Widget {
        if #available(iOS 16.1, *) {
            LiveActivityWidgetLiveActivity()
        }
        // Optional: Add other widgets here if needed
        // LiveActivityWidget()
        // LiveActivityWidgetControl()
    }
}
