//
//  Screenshot.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import Foundation
import SwiftData

@Model
final class Screenshot {
    var timestamp: Date
    var imagePath: String?
    var thumbnailPath: String?

    init(timestamp: Date, imagePath: String? = nil, thumbnailPath: String? = nil) {
        self.timestamp = timestamp
        self.imagePath = imagePath
        self.thumbnailPath = thumbnailPath
    }
}
