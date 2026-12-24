//
//  PaymentMethodsView.swift
//  Loomy
//
//  Settings → Payment Methods: add, rename, reorder and archive the ways students pay (R2.2).
//

import SwiftUI
import SwiftData

struct PaymentMethodsView: View {
    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Query private var methods: [PaymentMethod]

    @State private var editing: EditTarget?
    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = 28
    @State private var errorMessage: String?

    private enum EditTarget: Identifiable {
        case new
        case existing(PaymentMethod)

        var id: PersistentIdentifier? {
            switch self {
            case .new: nil
            case .existing(let method): method.persistentModelID
            }
        }
    }

    var body: some View {
        let active = PaymentMethodList.active(methods)
        let archived = PaymentMethodList.archived(methods)

        List {
            Section {
                ForEach(active) { method in
                    Button { editing = .existing(method) } label: { row(method) }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button("Archive", systemImage: "archivebox") { archive(method) }
                                .tint(theme.secondaryText)
                        }
                        .contextMenu {
                            Button("Edit", systemImage: "pencil") { editing = .existing(method) }
                            Button("Archive", systemImage: "archivebox") { archive(method) }
                        }
                }
                .onMove { source, destination in
                    PaymentMethodList.move(active, fromOffsets: source, toOffset: destination)
                    save()
                }

                Button {
                    editing = .new
                } label: {
                    Label("Add Method", systemImage: "plus.circle.fill")
                        .foregroundStyle(theme.accent)
                }
            } header: {
                Text("Offered when recording a payment")
            } footer: {
                Text("Tap Edit to reorder. Archive a method from its menu (touch and hold) or by swiping; archived methods stay on the payments that used them.")
            }
            .listRowBackground(theme.surface)

            if !archived.isEmpty {
                Section("Archived") {
                    ForEach(archived) { method in
                        // A menu on tap, so restoring never depends on swiping.
                        Menu {
                            archivedActions(method)
                        } label: {
                            row(method)
                        }
                        .buttonStyle(.plain)
                        .swipeActions { archivedActions(method) }
                        .accessibilityHint("Shows Restore and Delete")
                    }
                }
                .listRowBackground(theme.surface)
            }
        }
        .applyLoomyTheme()
        .navigationTitle("Payment Methods")
        .readableWidth()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .sheet(item: $editing) { target in
            switch target {
            case .new: PaymentMethodEditor(method: nil, methods: methods)
            case .existing(let method): PaymentMethodEditor(method: method, methods: methods)
            }
        }
        .alert("Couldn't save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    @ViewBuilder
    private func archivedActions(_ method: PaymentMethod) -> some View {
        Button("Restore", systemImage: "arrow.uturn.backward") { restore(method) }
            .tint(theme.accent)
        if method.payments.isEmpty {
            Button("Delete", systemImage: "trash", role: .destructive) { delete(method) }
        }
    }

    private func row(_ method: PaymentMethod) -> some View {
        LargeTextStack(spacing: 12) {
            Image(systemName: method.systemImage)
                .foregroundStyle(method.isArchived ? theme.secondaryText : theme.accent)
                .frame(width: iconWidth)
                .accessibilityHidden(true)
            Text(method.name)
                .foregroundStyle(method.isArchived ? theme.secondaryText : theme.text)
            RowSpacer()
            let count = method.payments.count
            if count > 0 {
                Text("^[\(count) payment](inflect: true)")
                    .font(.caption)
                    .foregroundStyle(theme.secondaryText)
            }
        }
        .contentShape(Rectangle())
    }

    private func archive(_ method: PaymentMethod) {
        PaymentMethodList.archive(method)
        save()
    }

    private func restore(_ method: PaymentMethod) {
        PaymentMethodList.restore(method, existing: methods)
        save()
    }

    private func delete(_ method: PaymentMethod) {
        do {
            try PaymentMethodList.delete(method, in: modelContext)
            try modelContext.save()
        } catch PaymentMethodList.Problem.inUse {
            errorMessage = String(localized: "This method is used by payments, so it can only be archived.")
        } catch {
            modelContext.rollback()
            errorMessage = error.localizedDescription
        }
    }

    private func save() {
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            errorMessage = error.localizedDescription
        }
    }
}

/// Adds a method or changes its name and kind.
private struct PaymentMethodEditor: View {
    let method: PaymentMethod?
    let methods: [PaymentMethod]

    @Environment(\.theme) private var theme
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var kind = PaymentMethodKind.wallet
    @State private var errorMessage: String?
    @FocusState private var nameFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name, for example Bit", text: $name)
                        .accessibilityLabel("Name")
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .focused($nameFocused)
                        .submitLabel(.done)
                        .onSubmit(save)
                    Picker("Type", selection: $kind) {
                        ForEach(PaymentMethodKind.allCases, id: \.self) { kind in
                            Label(kind.title, systemImage: kind.systemImage).tag(kind)
                        }
                    }
                    .accessibilityValue(Text(kind.title))
                } footer: {
                    Text("The type sets the icon.")
                }
                .listRowBackground(theme.surface)

                if let method {
                    Section {
                        Button("Archive Method", systemImage: "archivebox") {
                            PaymentMethodList.archive(method)
                            do {
                                try modelContext.save()
                                dismiss()
                            } catch {
                                modelContext.rollback()
                                errorMessage = error.localizedDescription
                            }
                        }
                    } footer: {
                        Text("It stays on the payments that used it and can be restored later.")
                    }
                    .listRowBackground(theme.surface)
                }
            }
            .applyLoomyTheme()
            .navigationTitle(method == nil ? "New Method" : "Edit Method")
            .readableWidth()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    SaveButton(action: save)
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                name = method?.name ?? ""
                kind = method?.kind ?? .wallet
                nameFocused = method == nil
            }
            .alert("Couldn't save", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        do {
            if let method {
                try PaymentMethodList.edit(method, name: name, kind: kind, existing: methods)
            } else {
                try PaymentMethodList.add(name: name, kind: kind, existing: methods, in: modelContext)
            }
            try Persistence.saveAction(modelContext)
            dismiss()
        } catch PaymentMethodList.Problem.duplicateName {
            errorMessage = String(localized: "A method with this name already exists. Archived methods can be restored from the list.")
        } catch {
            errorMessage = Persistence.formFailureMessage
        }
    }
}

extension PaymentMethodKind {
    var title: LocalizedStringKey {
        switch self {
        case .cash: "Cash"
        case .bank: "Bank"
        case .wallet: "App or wallet"
        case .card: "Card"
        case .other: "Other"
        }
    }
}
