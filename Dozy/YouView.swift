import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

struct YouView: View {
    let store: DoseStore

    @State private var isPermissionDenied = false
    @State private var isConfirmingReset = false

    var body: some View {
        ScreenLayout(message: message) {
            Card {
                field("Your name", text: store.binding(\.ownerName))
                Divider()
                field("Medicine", text: store.binding(\.medicationName))
                Divider()
                field("Dose", text: store.binding(\.strength))
            }
            Card {
                Toggle("Daily reminder", isOn: reminderBinding)
                    .accessibilityIdentifier("daily-reminder")
                if store.profile.isReminderOn {
                    DatePicker("Time", selection: timeBinding, displayedComponents: .hourAndMinute)
                }
                Divider()
                Toggle("Sounds", isOn: store.binding(\.isSoundOn))
                Divider()
                HStack {
                    Text("Appearance")
                    Spacer()
                    Picker("Appearance", selection: store.binding(\.appearance)) {
                        ForEach(Appearance.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 190)
                }
            }
            .tint(DozyPalette.avatar)
            Card {
                ShareLink(
                    item: HistoryExport(csv: store.csv),
                    preview: SharePreview("Dozy history")
                ) {
                    rowLabel("Export history", symbol: "square.and.arrow.up")
                }
                Divider()
                Button { isConfirmingReset = true } label: {
                    rowLabel("Delete all data", symbol: "trash")
                        .foregroundStyle(DozyPalette.ring)
                }
            }
            VStack(spacing: 4) {
                Text("Everything stays on this iPhone.")
                if let url = URL(string: "https://x.com/RaotoleAditya") {
                    Link("Design by Aditya Raotole", destination: url)
                        .underline()
                        .frame(minHeight: 44)
                }
            }
            .font(DozyFont.semibold.size(14))
            .foregroundStyle(DozyPalette.secondary)
        }
        .scrollDismissesKeyboard(.interactively)
        .notificationPermissionAlert(isPresented: $isPermissionDenied)
        .confirmationDialog("Delete all data?", isPresented: $isConfirmingReset, titleVisibility: .visible) {
            Button("Delete everything", role: .destructive) { store.deleteAll() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your history, stock and settings will be erased. This can't be undone.")
        }
    }

    private var message: DoseMessage {
        let name = store.profile.ownerName.trimmingCharacters(in: .whitespaces)
        return DoseMessage(
            headline: name.isEmpty ? "Hi there." : "Hi, \(name).",
            detail: store.profile.isReminderOn
                ? "Every day at \(DozyDate.time(minutes: store.profile.reminderMinutes))."
                : "No reminder set."
        )
    }

    private var reminderBinding: Binding<Bool> {
        Binding {
            store.profile.isReminderOn
        } set: { isOn in
            Task { isPermissionDenied = await !store.setNotification(\.isReminderOn, to: isOn) }
        }
    }

    private var timeBinding: Binding<Date> {
        Binding {
            DozyDate.clock(minutes: store.profile.reminderMinutes)
        } set: { date in
            store.update { $0.reminderMinutes = DozyDate.minutes(from: date) }
        }
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        HStack {
            Text(title)
            TextField(title, text: text)
                .font(DozyFont.regular.size(16))
                .multilineTextAlignment(.trailing)
                .autocorrectionDisabled()
                .submitLabel(.done)
        }
    }

    private func rowLabel(_ title: String, symbol: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
        }
        .frame(minHeight: 28)
        .contentShape(Rectangle())
    }
}

struct HistoryExport: Transferable {
    let csv: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { export in
            Data(export.csv.utf8)
        }
        .suggestedFileName("Dozy history.csv")
    }
}
