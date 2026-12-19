//
//  AppEnums.swift
//  Loomy
//
//  Created by Tasneem Sh.Y. on 25/04/2026.
//

import Foundation

// MARK: - Global App Settings
enum Currency: String, CaseIterable, Codable {
    case ils = "₪"
    case usd = "$"
    case eur = "€"
    case gbp = "£"
    case jod = "JD"
    
    var name: String {
        switch self {
        case .ils: return "ILS"
        case .usd: return "USD"
        case .eur: return "EUR"
        case .gbp: return "GBP"
        case .jod: return "JOD"
        }
    }

    /// What amounts show. The raw value is what is saved, so "JD" has to stay there.
    var symbol: String { self == .jod ? name : rawValue }

    /// "₪ (ILS)", or just "JOD", which has no symbol of its own.
    var pickerLabel: String { symbol == name ? name : "\(symbol) (\(name))" }
}
