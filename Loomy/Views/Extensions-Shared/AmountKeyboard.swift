//
//  AmountKeyboard.swift
//  Loomy
//

import SwiftUI

extension View {
    /// The number pad on iPhone. On iPad that pad floats over the form and covers Save,
    /// so the full keyboard opens at the bottom, already showing numbers.
    func amountKeyboard() -> some View {
        keyboardType(UIDevice.current.userInterfaceIdiom == .pad ? .numbersAndPunctuation : .decimalPad)
    }
}
