//
//  ContactLink.swift
//  Loomy
//
//  Links that call or write to a phone number as it was typed.
//

import Foundation

nonisolated enum ContactLink {
    static func call(_ phone: String) -> URL? {
        dialable(phone).flatMap { URL(string: "tel:\($0)") }
    }

    static func message(_ phone: String) -> URL? {
        dialable(phone).flatMap { URL(string: "sms:\($0)") }
    }

    /// Opens the WhatsApp app itself, so the number doesn't pass through a website first.
    /// Nil when the country isn't known: WhatsApp only finds full international numbers.
    static func whatsApp(_ phone: String, region: String? = Locale.current.region?.identifier) -> URL? {
        international(phone, region: region).flatMap { URL(string: "whatsapp://send?phone=\($0)") }
    }

    /// The number with the digits 0-9. Arabic digits would show its groups in reverse order.
    static func display(_ phone: String) -> String {
        String(phone.map { character in
            guard !character.isASCII, let digit = character.wholeNumberValue, (0...9).contains(digit) else { return character }
            return Character(String(digit))
        })
    }

    /// Digits only, with the plus of an international number. Nil without any digit.
    static func dialable(_ phone: String) -> String? {
        let isInternational = phone.first { $0 == "+" || $0.wholeNumberValue != nil } == "+"
        // "+44 (0)20" : that 0 is only dialed inside the country.
        let dialed = isInternational ? phone.replacing("(0)", with: "") : phone
        let digits = dialed.compactMap { $0.wholeNumberValue.map(String.init) }.joined()
        guard !digits.isEmpty else { return nil }
        return isInternational ? "+" + digits : digits
    }

    /// Country code and number, without a plus: "050-123 4567" in Israel is "972501234567".
    static func international(_ phone: String, region: String?) -> String? {
        guard let number = dialable(phone) else { return nil }
        if number.hasPrefix("+") { return String(number.dropFirst()) }
        if number.hasPrefix("00") { return String(number.dropFirst(2)) }
        guard let region else { return nil }
        if ["US", "CA"].contains(region) {
            return number.count == 10 ? "1" + number : (number.count == 11 && number.hasPrefix("1") ? number : nil)
        }
        guard number.hasPrefix("0"), let code = countryCodes[region] else { return nil }
        return code + number.dropFirst()
    }

    /// Countries whose local numbers start with a 0 that is dropped abroad.
    private static let countryCodes = [
        "IL": "972", "PS": "970", "JO": "962", "EG": "20", "SA": "966", "AE": "971", "LB": "961", "SY": "963", "IQ": "964",
        "MA": "212", "DZ": "213", "TR": "90", "GB": "44", "DE": "49", "FR": "33", "NL": "31", "AU": "61", "IN": "91",
    ]
}
