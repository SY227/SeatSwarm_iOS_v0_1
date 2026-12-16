import Foundation
import os

/// Opt-out switches for isolated playtests. No defaults are written to the player's save.
enum BuildOptions {
    static let log = OSLog(subsystem: "ai.foxforgestudio.seats", category: .pointsOfInterest)
    static let current = ExperienceFlags(arguments: ProcessInfo.processInfo.arguments)
    static let dailySeat = current.dailySeat
    static let album = current.album
    static let chains = current.chains
    static let surprises = current.surprises
    static let story = current.story
    static let juice = current.juice
    static let completion = current.completion
    static let lessons = current.lessons
}
