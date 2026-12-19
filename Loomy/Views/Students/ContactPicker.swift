//
//  ContactPicker.swift
//  Loomy
//
//  Apple's contact picker. Loomy gets only the contact that was chosen, so it needs no access to Contacts.
//

import ContactsUI
import SwiftUI

struct PickedContact: Equatable {
    var name: String
    var phone: String
}

extension View {
    func contactPicker(isPresented: Binding<Bool>, onPick: @escaping (PickedContact) -> Void) -> some View {
        background(ContactPickerPresenter(isPresented: isPresented, onPick: onPick).accessibilityHidden(true))
    }
}

/// Presents the picker from UIKit: inside a SwiftUI sheet it would close the form together with itself.
private struct ContactPickerPresenter: UIViewControllerRepresentable {
    @Binding var isPresented: Bool
    let onPick: (PickedContact) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> UIViewController { UIViewController() }

    func updateUIViewController(_ host: UIViewController, context: Context) {
        context.coordinator.onPick = onPick
        context.coordinator.onClose = { isPresented = false }
        guard isPresented, host.presentedViewController == nil else { return }
        let picker = CNContactPickerViewController()
        picker.delegate = context.coordinator
        picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
        // With several numbers, the contact opens so one can be chosen.
        picker.predicateForSelectionOfContact = NSPredicate(format: "phoneNumbers.@count <= 1")
        picker.presentationController?.delegate = context.coordinator
        host.present(picker, animated: true)
    }

    final class Coordinator: NSObject, CNContactPickerDelegate, UIAdaptivePresentationControllerDelegate {
        var onPick: (PickedContact) -> Void = { _ in }
        var onClose: () -> Void = {}

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            finish(contact, phone: contact.phoneNumbers.first?.value)
        }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contactProperty: CNContactProperty) {
            finish(contactProperty.contact, phone: contactProperty.value as? CNPhoneNumber)
        }

        func contactPickerDidCancel(_ picker: CNContactPickerViewController) { onClose() }

        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) { onClose() }

        private func finish(_ contact: CNContact, phone: CNPhoneNumber?) {
            let hasFullName = contact.areKeysAvailable([CNContactFormatter.descriptorForRequiredKeys(for: .fullName)])
            let name = hasFullName ? CNContactFormatter.string(from: contact, style: .fullName) : nil
            onPick(PickedContact(name: name ?? "", phone: phone?.stringValue ?? ""))
            onClose()
        }
    }
}
