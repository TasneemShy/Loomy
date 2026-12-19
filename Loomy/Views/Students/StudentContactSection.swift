//
//  StudentContactSection.swift
//  Loomy
//
//  Call, message or WhatsApp the student or their parent.
//

import SwiftUI

struct StudentContactSection: View {
    let student: Student
    @Environment(\.theme) private var theme
    @State private var problem: String?

    var body: some View {
        let phone = student.phoneNumber ?? ""
        let parentPhone = student.parentPhoneNumber ?? ""
        if !phone.isEmpty || !parentPhone.isEmpty {
            Section("Contact") {
                if !phone.isEmpty {
                    ContactRow(name: student.name, phone: phone, problem: $problem)
                }
                if !parentPhone.isEmpty {
                    ContactRow(name: parentName, phone: parentPhone, problem: $problem)
                }
            }
            .listRowBackground(theme.surface)
            .alert("Couldn't open", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
        }
    }

    private var parentName: String {
        guard let name = student.parentName, !name.isEmpty else { return String(localized: "Parent") }
        return name
    }
}

private struct ContactRow: View {
    let name: String
    let phone: String
    @Binding var problem: String?
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL

    var body: some View {
        LargeTextStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                Text(ContactLink.display(phone))
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
                    .wholeAmount()
            }
            .accessibilityElement(children: .combine)
            RowSpacer()
            HStack(spacing: 10) {
                if let call = ContactLink.call(phone) {
                    Button { open(call, failure: String(localized: "This device can't make calls.")) } label: {
                        ContactIcon(systemName: "phone.fill")
                    }
                    .accessibilityLabel("Call \(name)")
                }
                if let message = ContactLink.message(phone) {
                    messageButton(message)
                        .accessibilityLabel("Message \(name)")
                }
            }
            .buttonStyle(.borderless) // or a tap anywhere in the row would press both
        }
    }

    /// Asks which app only when there is a choice.
    @ViewBuilder
    private func messageButton(_ message: URL) -> some View {
        if let whatsApp = ContactLink.whatsApp(phone) {
            Menu {
                Button("Messages") { openMessages(message) }
                Button("WhatsApp") { open(whatsApp, failure: String(localized: "WhatsApp isn't installed on this device.")) }
            } label: {
                ContactIcon(systemName: "message.fill")
            }
        } else {
            Button { openMessages(message) } label: {
                ContactIcon(systemName: "message.fill")
            }
        }
    }

    private func openMessages(_ url: URL) {
        open(url, failure: String(localized: "This device can't send messages."))
    }

    private func open(_ url: URL, failure: String) {
        openURL(url) { accepted in
            if !accepted { problem = failure }
        }
    }
}

private struct ContactIcon: View {
    let systemName: String
    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 44

    var body: some View {
        Image(systemName: systemName)
            .foregroundStyle(theme.accent)
            .frame(width: size, height: size)
            .background(theme.accent.opacity(0.12), in: Circle())
            .contentShape(Circle())
    }
}
