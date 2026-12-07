//
//  CruiseWidgetsBundle.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import WidgetKit
import SwiftUI

@main
struct CruiseWidgetsBundle: WidgetBundle {
    var body: some Widget {
        AllAboardWidget()
        AllAboardLiveActivity()
    }
}
