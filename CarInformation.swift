import SwiftUI

struct CarInformationView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore

    @State private var make: String = ""
    @State private var model: String = ""
    @State private var year: Int = Calendar.current.component(.year, from: Date())
    @State private var color: String = ""
    @State private var licensePlate: String = ""

    private let minYear: Int = 1980
    private let maxYear: Int = Calendar.current.component(.year, from: Date()) + 1

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("Vehicle Information")
                    .font(.largeTitle.bold())
                    .foregroundColor(Color(red: 56/255, green: 182/255, blue: 255/255))
                    .padding(.top, 24)

                VStack(alignment: .leading, spacing: 16) {
                    field("Make", text: $make, placeholder: "e.g. Toyota")
                    field("Model", text: $model, placeholder: "e.g. Camry")

                    Picker("Year", selection: $year) {
                        ForEach((minYear...maxYear).reversed(), id: \.self) {
                            Text(String($0)).tag($0)
                        }
                    }
                    .pickerStyle(.menu)

                    field("Color", text: $color, placeholder: "e.g. Black")
                    field("License Plate", text: $licensePlate, placeholder: "e.g. ABC1234")

                    NavigationLink {
                        ChooseGasolineGradeView()
                            .environmentObject(checkout)
                    } label: {
                        Text("Continue")
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(isValid ? Color(red: 56/255, green: 182/255, blue: 255/255) : Color.gray.opacity(0.4))
                            .foregroundColor(.white)
                            .cornerRadius(14)
                    }
                    .disabled(!isValid)
                    .simultaneousGesture(TapGesture().onEnded {
                        checkout.draft.car.make = make
                        checkout.draft.car.model = model
                        checkout.draft.car.year = year
                        checkout.draft.car.color = color
                        checkout.draft.car.licensePlate = licensePlate
                    })
                }
                .padding(20)
            }
            .padding(.horizontal, 20)
        }
        .onAppear {
            make = checkout.draft.car.make
            model = checkout.draft.car.model
            year = checkout.draft.car.year ?? year
            color = checkout.draft.car.color
            licensePlate = checkout.draft.car.licensePlate
        }
    }

    private func field(_ label: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.subheadline.weight(.semibold))
            TextField(placeholder, text: text)
                .padding(10)
                .background(Color(.systemGray6))
                .cornerRadius(10)
        }
    }

    private var isValid: Bool {
        !make.isEmpty && !model.isEmpty && !licensePlate.isEmpty
    }
}
