//
//  HomeShell.swift
//  Gas Me Up
//
//  Created by Stephens Edge on 10/22/25.
//

import SwiftUI

// MARK: - Color Hex support
extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB,
                  red: Double(r)/255,
                  green: Double(g)/255,
                  blue: Double(b)/255,
                  opacity: Double(a)/255)
    }
}

// MARK: - Brand Colors
enum GMU {
    static let blue = Color(hex: "#38B6FF")
    static let textSecondary = Color.secondary
    static let surface = Color(.secondarySystemBackground)
    static let bubble = Color.blue.opacity(0.08)
}

// MARK: - Button Styles
struct GMUPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
            .background(GMU.blue)
            .foregroundColor(.white)
            .cornerRadius(14)
            .shadow(color: GMU.blue.opacity(configuration.isPressed ? 0.1 : 0.3),
                    radius: configuration.isPressed ? 4 : 10,
                    x: 0, y: configuration.isPressed ? 1 : 4)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct GMUSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity)
            .background(GMU.surface)
            .foregroundColor(GMU.blue)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(GMU.blue, lineWidth: 1))
            .cornerRadius(14)
            .shadow(color: Color.black.opacity(configuration.isPressed ? 0.03 : 0.08),
                    radius: configuration.isPressed ? 2 : 6,
                    x: 0, y: configuration.isPressed ? 0 : 2)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Price Pill
struct PricePill: View {
    var body: some View {
        HStack(spacing: 10) {
            Text("87 Regular")
                .font(.subheadline.weight(.semibold))
                .padding(.vertical, 6)
                .padding(.horizontal, 10)
                .background(GMU.blue.opacity(0.12))
                .foregroundColor(GMU.blue)
                .clipShape(Capsule())

            Divider()

            Text("$—.—")
                .font(.title3.weight(.bold))

            Spacer()

            Text("As of —")
                .font(.caption)
                .foregroundStyle(GMU.textSecondary)
        }
        .padding(14)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.black.opacity(0.05), lineWidth: 0.5)
        )
    }
}

// MARK: - Home View
struct HomeView: View {
    var body: some View {
        ZStack {
            BubbleBackground()

            ScrollView {
                VStack(spacing: 20) {
                    Image("gasmeuplogo1")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: 220)
                        .padding(.top, 16)

                    VStack(spacing: 8) {
                        Text("welcome to gas me up")
                            .textCase(.uppercase)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(GMU.blue)

                        Text("Safe, affordable, and time-saving. On-demand mobile fueling is here.")
                            .font(.title2.weight(.bold))
                            .multilineTextAlignment(.center)

                       
                    }
                    .padding(.horizontal)

                    PricePill()
                        .padding(.horizontal)

                    VStack(spacing: 12) {
                        NavigationLink(destination: ChooseRefillView()) {
                            Label("Refill Now", systemImage: "fuelpump.fill")
                        }
                        .buttonStyle(GMUPrimaryButtonStyle())

                        Button {
                            print("Become a Subscriber tapped")
                        } label: {
                            Label("Become a Subscriber", systemImage: "person.crop.circle.badge.plus")
                        }
                        .buttonStyle(GMUSecondaryButtonStyle())
                    }
                    .padding(.horizontal)
                    .padding(.bottom, 40)
                }
            }
        }
        .navigationBarTitle("Gas Me Up", displayMode: .inline)
        .onAppear {
            // Top nav bar appearance (blue)
            let appearance = UINavigationBarAppearance()
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = UIColor(Color(hex: "#38B6FF"))
            appearance.titleTextAttributes = [.foregroundColor: UIColor.white]
            appearance.largeTitleTextAttributes = [.foregroundColor: UIColor.white]

            UINavigationBar.appearance().standardAppearance = appearance
            UINavigationBar.appearance().scrollEdgeAppearance = appearance
            UINavigationBar.appearance().compactAppearance = appearance
            UINavigationBar.appearance().tintColor = .white

            // Bottom tab bar appearance (blue)
            let tabBarAppearance = UITabBarAppearance()
            tabBarAppearance.configureWithOpaqueBackground()
            tabBarAppearance.backgroundColor = UIColor(Color(hex: "#38B6FF"))
            tabBarAppearance.stackedLayoutAppearance.selected.iconColor = .white
            tabBarAppearance.stackedLayoutAppearance.selected.titleTextAttributes = [.foregroundColor: UIColor.white]
            tabBarAppearance.stackedLayoutAppearance.normal.iconColor = UIColor.white.withAlphaComponent(0.8)
            tabBarAppearance.stackedLayoutAppearance.normal.titleTextAttributes = [.foregroundColor: UIColor.white.withAlphaComponent(0.8)]
            UITabBar.appearance().standardAppearance = tabBarAppearance
            UITabBar.appearance().scrollEdgeAppearance = tabBarAppearance
        }
    }
}

// MARK: - Tab View
struct RootTabs: View {
    var body: some View {
        TabView {
            NavigationStack { HomeView() }
                .tabItem {
                    Label("Home", systemImage: "house.fill")
                }

            NavigationStack { HowItWorksView() }
                .tabItem {
                    Label("How it Works", systemImage: "list.bullet.rectangle.portrait")
                }

            NavigationStack { PricingView() }
                .tabItem {
                    Label("Pricing", systemImage: "tag.fill")
                }

            NavigationStack { ContactView() }
                .tabItem {
                    Label("Contact", systemImage: "envelope.fill")
                }
        }
    }
}

// MARK: - Other Screens
struct HowItWorksView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("How it Works")
                    .font(.largeTitle.bold())
                Text("Schedule, park, pop your fuel door, and we handle the rest—contactless.")
                    .foregroundStyle(GMU.textSecondary)
            }
            .padding()
        }
        .navigationTitle("How it Works")
    }
}

struct PricingView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Pricing")
                    .font(.largeTitle.bold())
                Text("Subscribers pay a monthly fee and enjoy no service fee; one-time deliveries have a simple service fee + cost of gas.")
                    .foregroundStyle(GMU.textSecondary)
            }
            .padding()
        }
        .navigationTitle("Pricing")
    }
}

struct ContactView: View {
    var body: some View {
        List {
            Section("Email") {
                Link("support: gasmeup.help@gmail.com", destination: URL(string: "mailto:gasmeup.help@gmail.com")!)
                Link("account management: gasmeup.acctmgmt@gmail.com", destination: URL(string: "mailto:gasmeup.acctmgmt@gmail.com")!)
            }
            Section("Phone") {
                Link("Customer Support: (412) 484-2777", destination: URL(string: "tel:14124842777")!)
            }
            Section("Social") {
                Link("Instagram: @OfficialGasMeUp", destination: URL(string: "https://www.instagram.com/officialgasmeup/")!)
            }
        }
        .navigationTitle("Contact")
    }
}

// MARK: - Background Bubbles
struct BubbleBackground: View {
    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()

            Circle()
                .fill(GMU.bubble)
                .frame(width: 260, height: 260)
                .blur(radius: 6)
                .offset(x: -140, y: -220)

            Circle()
                .fill(GMU.bubble)
                .frame(width: 180, height: 180)
                .blur(radius: 6)
                .offset(x: 130, y: -120)

            Circle()
                .fill(GMU.bubble)
                .frame(width: 220, height: 220)
                .blur(radius: 6)
                .offset(x: 160, y: 360)
        }
    }
}

// MARK: - App Entry
struct ContentView2: View {
    var body: some View {
        RootTabs()
    }
}

#Preview {
    ContentView2()
}
