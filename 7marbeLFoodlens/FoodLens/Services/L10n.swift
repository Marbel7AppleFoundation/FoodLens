//
//  L10n.swift
//  FoodLens
//
//  L'app è solo in inglese. `tr` serve a comporre i testi con i segnaposto
//  (%@, %d) in un punto solo.
//

import Foundation

func tr(_ text: String, _ args: CVarArg...) -> String {
    args.isEmpty ? text : String(format: text, arguments: args)
}
