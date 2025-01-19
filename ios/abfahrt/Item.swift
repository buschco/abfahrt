//
//  Item.swift
//  abfahrt
//
//  Created by Colin Busch on 19.01.25.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
