import SwiftUI

struct RefillsView: View {
    let store: DoseStore

    @State private var isAddingBox = false
    @State private var isPermissionDenied = false

    var body: some View {
        ScreenLayout(message: message) {
            if let stock = store.profile.stock {
                Card {
                    HStack {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("\(stock)")
                                .font(DozyFont.bold.size(44, relativeTo: .largeTitle))
                                .contentTransition(.numericText())
                            Text("pills at home")
                                .foregroundStyle(DozyPalette.secondary)
                        }
                        Spacer()
                        Stepper("Pills at home", value: store.stockBinding, in: 0...999)
                            .labelsHidden()
                    }
                }
            }

            Button("I got a new box") { isAddingBox = true }
                .buttonStyle(PrimaryButtonStyle())

            if store.profile.stock != nil {
                Card {
                    Toggle("Warn me before I run out", isOn: alertBinding)
                        .tint(DozyPalette.avatar)
                    if store.profile.isRefillAlertOn {
                        Stepper(
                            "\(store.profile.refillLeadDays) days before",
                            value: store.binding(\.refillLeadDays),
                            in: 1...30
                        )
                    }
                }
            }

            if hasBoxDetails {
                Card {
                    if !store.profile.lot.isEmpty { ValueRow(title: "Lot", value: store.profile.lot) }
                    if !store.profile.expiry.isEmpty { ValueRow(title: "Expires", value: store.profile.expiry) }
                    if store.profile.isExpired {
                        Label("This box has expired. Ask your pharmacist about it.", systemImage: "exclamationmark.triangle")
                            .font(DozyFont.semibold.size(14))
                            .foregroundStyle(DozyPalette.ring)
                    }
                }
            }
        }
        .sheet(isPresented: $isAddingBox) { NewBoxView(store: store) }
        .notificationPermissionAlert(isPresented: $isPermissionDenied)
    }

    private var hasBoxDetails: Bool {
        !store.profile.lot.isEmpty || !store.profile.expiry.isEmpty
    }

    private var message: DoseMessage {
        guard let stock = store.profile.stock else {
            return DoseMessage(headline: "How many are left?", detail: "Add your box to start.")
        }
        guard let last = store.lastCoveredDay else {
            return DoseMessage(headline: "You're out of pills.", detail: "Time to restock.")
        }
        let day = DozyDate.day(Day.date(from: last), month: .abbreviated)
        let isLow = stock <= store.profile.refillLeadDays
        return DoseMessage(
            headline: isLow ? "Running low." : "You're stocked.",
            detail: "Enough until \(day)."
        )
    }

    private var alertBinding: Binding<Bool> {
        Binding {
            store.profile.isRefillAlertOn
        } set: { isOn in
            Task { isPermissionDenied = await !store.setNotification(\.isRefillAlertOn, to: isOn) }
        }
    }
}

struct NewBoxView: View {
    let store: DoseStore

    @Environment(\.dismiss) private var dismiss
    @State private var count = 30
    @State private var lot = ""
    @State private var expiry = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Pills in the box") {
                        TextField("30", value: $count, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Lot") {
                        TextField("On the box", text: $lot)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Expires") {
                        TextField("MM/YYYY", text: $expiry)
                            .keyboardType(.numbersAndPunctuation)
                            .multilineTextAlignment(.trailing)
                    }
                } footer: {
                    Text("These pills are added to what you have at home. Lot and expiry are optional.")
                }
            }
            .navigationTitle("New box")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        store.addBox(count: count, lot: lot, expiry: expiry)
                        dismiss()
                    }
                    .disabled(!(1...500).contains(count))
                }
            }
        }
        .font(DozyFont.semibold.size(16))
        .tint(DozyPalette.avatar)
        .presentationDetents([.medium, .large])
    }
}

extension View {
    func notificationPermissionAlert(isPresented: Binding<Bool>) -> some View {
        alert("Notifications are off", isPresented: isPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Turn them on for Dozy in the iPhone Settings app, then try again.")
        }
    }
}
