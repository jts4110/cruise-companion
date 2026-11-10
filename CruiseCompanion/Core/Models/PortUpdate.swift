//
//  PortUpdate.swift
//  CruiseCompanion
//
import Foundation

// What is sent when editing a port. The location and time zone stay fixed.
struct PortUpdate: Encodable {
    var name: String
    var arrivalAt: Date
    var allAboardAt: Date
    var notes: String?

    enum CodingKeys: String, CodingKey {
        case name
        case arrivalAt = "arrival_at"
        case allAboardAt = "all_aboard_at"
        case notes
    }

    // Always sends notes, even when empty, so clearing the notes really clears them
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(arrivalAt, forKey: .arrivalAt)
        try container.encode(allAboardAt, forKey: .allAboardAt)
        try container.encode(notes, forKey: .notes)
    }
}
