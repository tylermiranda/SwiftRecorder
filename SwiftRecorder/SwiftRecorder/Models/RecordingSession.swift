//
//  RecordingSession.swift
//  SwiftRecorder
//
//  Created by Tyler Miranda on 2/7/26.
//

import Foundation
import SwiftData

@Model
final class RecordingSession {
    var startTime: Date
    var endTime: Date?
    var duration: TimeInterval
    var filePath: String
    var frameRate: Double
    var width: Int
    var height: Int
    var fileSize: Int64
    var createdAt: Date

    init(startTime: Date, endTime: Date? = nil, duration: TimeInterval = 0, filePath: String, frameRate: Double, width: Int, height: Int, fileSize: Int64 = 0) {
        self.startTime = startTime
        self.endTime = endTime
        self.duration = duration
        self.filePath = filePath
        self.frameRate = frameRate
        self.width = width
        self.height = height
        self.fileSize = fileSize
        self.createdAt = Date()
    }
}
