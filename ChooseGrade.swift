import SwiftUI

struct ChooseGasolineGradeView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore
    @State private var selectedGrade: String? = nil

    var body: some View {
        VStack(spacing: 20) {
            Text("Select Gasoline Grade")
                .font(.largeTitle.bold())
                .foregroundColor(Color(red: 56/255, green: 182/255, blue: 255/255))
                .padding(.top, 24)

            gradeButton("Regular 87", grade: "87", enabled: true)
            gradeButton("Mid-Grade 89 (Coming Soon)", grade: "89", enabled: false)
            gradeButton("Premium 93 (Coming Soon)", grade: "93", enabled: false)

            Spacer()

            NavigationLink {
                LocationView()
                    .environmentObject(checkout)
            } label: {
                Text("Continue")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(selectedGrade != nil ? Color(red: 56/255, green: 182/255, blue: 255/255) : Color.gray.opacity(0.4))
                    .foregroundColor(.white)
                    .cornerRadius(14)
                    .padding(.horizontal, 20)
            }
            .disabled(selectedGrade == nil)
            .simultaneousGesture(TapGesture().onEnded {
                checkout.draft.gas.grade = selectedGrade ?? ""
            })
        }
        .padding(.horizontal, 20)
        .onAppear {
            selectedGrade = checkout.draft.gas.grade
        }
    }

    private func gradeButton(_ title: String, grade: String, enabled: Bool) -> some View {
        Button {
            if enabled { selectedGrade = grade }
        } label: {
            Text(title)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color(.secondarySystemBackground))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(selectedGrade == grade ? Color(red: 56/255, green: 182/255, blue: 255/255) : Color.gray.opacity(0.2), lineWidth: 2)
                )
                .cornerRadius(12)
        }
        .disabled(!enabled)
    }
}
