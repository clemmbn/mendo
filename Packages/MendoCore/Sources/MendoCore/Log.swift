// Log.swift
// Purpose: one place for the OSLog loggers shared by the core and the app.
// Constraint: never log task text. Log ids, counts and field names only.
import os

/// OSLog loggers, one per area. Stream them with:
/// `log stream --predicate 'subsystem == "dev.mendo"' --level debug`
public enum Log {
    public static let subsystem = "dev.mendo"
    public static let app = Logger(subsystem: subsystem, category: "app")
    public static let tasks = Logger(subsystem: subsystem, category: "tasks")
    public static let storage = Logger(subsystem: subsystem, category: "storage")
    public static let reminder = Logger(subsystem: subsystem, category: "reminder")
    public static let timer = Logger(subsystem: subsystem, category: "timer")
    public static let update = Logger(subsystem: subsystem, category: "update")
}
