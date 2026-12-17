import Foundation

/// The text of `key` in the person's language, from the packaged app's Localizable.strings.
public func localized(_ key: String) -> String { Bundle.main.localizedString(forKey: key, value: nil, table: nil) }
