import SwiftUI

struct DateAndTimeSelect: View {
    @EnvironmentObject var checkout: GMUCheckoutStore
    @State private var selectedDate = Date()
    @State private var selectedTime: Date = Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var timeOptions: [Date] = []
    @State private var showAlert = false

    var body: some View {
        VStack(spacing: 20) {
            Text("Select Date & Time")
                .font(.largeTitle.bold())
                .foregroundColor(Color(red: 56/255, green: 182/255, blue: 255/255))
                .padding(.top, 24)

            // Date Picker
            DatePicker("Choose a Date", selection: $selectedDate, displayedComponents: [.date])
                .datePickerStyle(.graphical)
                .onChange(of: selectedDate) { _, _ in
                    updateTimeOptions(for: selectedDate)
                }

            // Time Picker (1-hour slots)
            VStack(alignment: .leading) {
                Text("Select a Time Window")
                    .font(.headline)
                    .padding(.top, 10)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(timeOptions, id: \.self) { time in
                            Button(action: {
                                selectedTime = time
                            }) {
                                Text(timeLabel(for: time))
                                    .padding(.vertical, 10)
                                    .padding(.horizontal, 16)
                                    .background(
                                        selectedTime == time ?
                                            Color(red: 56/255, green: 182/255, blue: 255/255) :
                                            Color(.systemGray6)
                                    )
                                    .foregroundColor(selectedTime == time ? .white : .black)
                                    .cornerRadius(12)
                            }
                        }
                    }
                    .padding(.horizontal)
                }
            }

            Spacer()

            NavigationLink {
                ReviewAndSubmitView()
                    .environmentObject(checkout)
            } label: {
                Text("Continue")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(red: 56/255, green: 182/255, blue: 255/255))
                    .foregroundColor(.white)
                    .cornerRadius(14)
            }
            .padding(.horizontal, 20)
            .simultaneousGesture(TapGesture().onEnded {
                let cal = Calendar.current
                let startDate = combine(date: selectedDate, time: selectedTime)
                let endDate = cal.date(byAdding: .hour, value: 1, to: startDate) ?? startDate
                checkout.draft.appointment.startDate = startDate
                checkout.draft.appointment.endDate = endDate
            })
        }
        .padding(.horizontal, 20)
        .onAppear {
            updateTimeOptions(for: selectedDate)
        }
    }

    // MARK: - Helpers

    private func updateTimeOptions(for date: Date) {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: date)
        // Weekends: 7am–12am, Weekdays: 5pm–12am
        let startHour = (weekday == 1 || weekday == 7) ? 7 : 17
        let endHour = 24
        timeOptions = (startHour..<endHour).compactMap {
            calendar.date(bySettingHour: $0, minute: 0, second: 0, of: date)
        }
        selectedTime = timeOptions.first ?? Date()
    }

    private func timeLabel(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h a"
        return formatter.string(from: date)
    }

    private func combine(date: Date, time: Date) -> Date {
        let cal = Calendar.current
        let dateComponents = cal.dateComponents([.year, .month, .day], from: date)
        let timeComponents = cal.dateComponents([.hour, .minute], from: time)
        return cal.date(from: DateComponents(year: dateComponents.year,
                                             month: dateComponents.month,
                                             day: dateComponents.day,
                                             hour: timeComponents.hour,
                                             minute: timeComponents.minute)) ?? date
    }
}
