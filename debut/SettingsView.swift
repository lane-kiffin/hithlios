import SwiftUI
import Combine

// MARK: - Settings View
// SettingsManager is now in Services/SettingsManager.swift
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var settings = SettingsManager.shared
    @State private var showingNotificationAlert = false
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                header
                
                // Settings List
                ScrollView {
                    VStack(spacing: 16) {
                        // Notifications Section
                        settingsSection(title: "NOTIFICATIONS") {
                            SettingsToggleRow(
                                icon: "bell.fill",
                                iconColor: Color(red: 1.0, green: 0.6, blue: 0.2),
                                title: "Push Notifications",
                                subtitle: "Trade alerts & updates",
                                isOn: $settings.pushNotificationsEnabled
                            )
                            .onChange(of: settings.pushNotificationsEnabled) { oldValue, newValue in
                                handleNotificationToggle(enabled: newValue)
                            }
                        }
                        
                        // Trading Section
                        settingsSection(title: "TRADING") {
                            SettingsToggleRow(
                                icon: "slider.horizontal.3",
                                iconColor: Color(red: 0.95, green: 0.6, blue: 0.1),
                                title: "Pro Mode",
                                subtitle: "Swipe-up drawer for trade controls (default shows all controls)",
                                isOn: $settings.proModeEnabled
                            )
                            
                            Divider()
                                .background(Color.white.opacity(0.1))
                            
                            SettingsToggleRow(
                                icon: "hand.draw.fill",
                                iconColor: Color(red: 0.2, green: 0.95, blue: 0.5),
                                title: "Pull to Spin",
                                subtitle: "Swipe down to open a trade instead of tapping",
                                isOn: $settings.pullToSpinEnabled
                            )
                            
                            Divider()
                                .background(Color.white.opacity(0.1))
                            
                            SettingsToggleRow(
                                icon: "iphone.badge.play",
                                iconColor: Color(red: 0.4, green: 0.85, blue: 1.0),
                                title: "Live Activities",
                                subtitle: "Show trade on Lock Screen & Dynamic Island",
                                isOn: $settings.liveActivitiesEnabled
                            )
                            
                            Divider()
                                .background(Color.white.opacity(0.1))
                            
                            SettingsToggleRow(
                                icon: "camera.fill",
                                iconColor: Color(red: 0.9, green: 0.9, blue: 0.9),
                                title: "Screenshot to Close",
                                subtitle: "Take a screenshot to instantly close your trade",
                                isOn: $settings.screenshotToCloseEnabled
                            )
                            
                            Divider()
                                .background(Color.white.opacity(0.1))
                            
                            SettingsToggleRow(
                                icon: "bolt.fill",
                                iconColor: Color(red: 1.0, green: 0.3, blue: 0.3),
                                title: "Holy Fuck Mode",
                                subtitle: "Maximum intensity: enhanced haptics, effects & celebrations",
                                isOn: $settings.holyFuckModeEnabled
                            )
                        }
                        
                        // Bet Presets Section
                        settingsSection(title: "TRADE AMOUNT PRESETS") {
                            BetPresetsSettingsRow(settings: settings)
                        }
                        
                        // iPad Display Section (only shown on iPad)
                        if UIDevice.current.userInterfaceIdiom == .pad {
                            settingsSection(title: "DISPLAY") {
                                SettingsToggleRow(
                                    icon: "rectangle.landscape.rotate",
                                    iconColor: Color(red: 0.4, green: 0.6, blue: 1.0),
                                    title: "Landscape Mode",
                                    subtitle: "Allow rotating to landscape orientation",
                                    isOn: $settings.iPadLandscapeEnabled
                                )
                            }
                        }
                        
                        // Info text
                        Text("Some features may require app restart to take effect.")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.4))
                            .padding(.top, 8)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                    .padding(.bottom, 40)
                }
            }
        }
        .alert("Notifications Disabled", isPresented: $showingNotificationAlert) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Cancel", role: .cancel) {
                settings.pushNotificationsEnabled = false
            }
        } message: {
            Text("To receive notifications, please enable them in your device settings.")
        }
    }
    
    // MARK: - Header
    private var header: some View {
        HStack {
            Button(action: {
                HapticManager.shared.buttonPress()
                dismiss()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white.opacity(0.7))
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.white.opacity(0.1)))
            }
            
            Spacer()
            
            Text("Settings")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(.white)
            
            Spacer()
            
            // Invisible spacer for centering
            Color.clear
                .frame(width: 36, height: 36)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }
    
    // MARK: - Settings Section
    private func settingsSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(1.5)
                .foregroundColor(.white.opacity(0.5))
                .padding(.leading, 4)
            
            VStack(spacing: 0) {
                content()
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
            )
        }
    }
    
    // MARK: - Notification Toggle Handler
    private func handleNotificationToggle(enabled: Bool) {
        if enabled {
            // Check current notification status
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                DispatchQueue.main.async {
                    if settings.authorizationStatus == .denied {
                        showingNotificationAlert = true
                    } else if settings.authorizationStatus == .notDetermined {
                        // Request permission
                        NotificationManager.shared.requestAuthorization()
                    } else if settings.authorizationStatus == .authorized {
                        // Re-register device token with backend
                        NotificationManager.shared.resendDeviceTokenIfNeeded()
                    }
                }
            }
        } else {
            // Remove device token from backend when disabled
            NotificationManager.shared.removeDeviceTokenFromBackend()
        }
    }
}

// MARK: - Settings Toggle Row
struct SettingsToggleRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String
    @Binding var isOn: Bool
    
    var body: some View {
        HStack(spacing: 14) {
            // Icon
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(iconColor.opacity(0.15))
                    .frame(width: 40, height: 40)
                
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(iconColor)
            }
            
            // Text
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.5))
                    .lineLimit(2)
            }
            
            Spacer()
            
            // Toggle
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(Color(red: 0.2, green: 0.95, blue: 0.5))
                .onChange(of: isOn) { _, _ in
                    HapticManager.shared.selectionChanged()
                }
        }
    }
}

// MARK: - Bet Presets Settings Row
struct BetPresetsSettingsRow: View {
    @ObservedObject var settings: SettingsManager
    
    @State private var editingPreset: Int? = nil
    @State private var tempValue: String = ""
    
    private let accentColor = Color(red: 0.2, green: 0.95, blue: 0.5)
    
    var body: some View {
        VStack(spacing: 16) {
            // Mode Toggle (Percent vs Dollar)
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color(red: 0.6, green: 0.4, blue: 1.0).opacity(0.15))
                        .frame(width: 40, height: 40)
                    
                    Image(systemName: settings.betPresetsUsePercent ? "percent" : "dollarsign")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(Color(red: 0.6, green: 0.4, blue: 1.0))
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Preset Mode")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text(settings.betPresetsUsePercent ? "Percentage of balance" : "Fixed dollar amounts")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.5))
                }
                
                Spacer()
                
                // Segmented control
                HStack(spacing: 0) {
                    modeButton(title: "%", isSelected: settings.betPresetsUsePercent) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            settings.betPresetsUsePercent = true
                            // Set default percentages
                            settings.betPreset1 = 25
                            settings.betPreset2 = 50
                            settings.betPreset3 = 100
                        }
                        HapticManager.shared.selectionChanged()
                    }
                    
                    modeButton(title: "$", isSelected: !settings.betPresetsUsePercent) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            settings.betPresetsUsePercent = false
                            // Set default amounts
                            settings.betPreset1 = 10
                            settings.betPreset2 = 50
                            settings.betPreset3 = 100
                        }
                        HapticManager.shared.selectionChanged()
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.white.opacity(0.05))
                )
            }
            
            Divider()
                .background(Color.white.opacity(0.1))
            
            // Preset Values
            HStack(spacing: 12) {
                presetValueButton(index: 1, value: settings.betPreset1) {
                    settings.betPreset1 = $0
                }
                
                presetValueButton(index: 2, value: settings.betPreset2) {
                    settings.betPreset2 = $0
                }
                
                presetValueButton(index: 3, value: settings.betPreset3) {
                    settings.betPreset3 = $0
                }
            }
            
            // Helper text
            Text(settings.betPresetsUsePercent 
                 ? "Tap to edit. Values are % of your balance."
                 : "Tap to edit. Values are fixed dollar amounts.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.4))
        }
    }
    
    private func modeButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundColor(isSelected ? .black : .white.opacity(0.6))
                .frame(width: 36, height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(isSelected ? accentColor : Color.clear)
                )
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private func presetValueButton(index: Int, value: Double, onUpdate: @escaping (Double) -> Void) -> some View {
        Button(action: {
            editingPreset = index
            tempValue = "\(Int(value))"
            HapticManager.shared.lightTap()
        }) {
            VStack(spacing: 4) {
                Text("Preset \(index)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.4))
                    .tracking(0.5)
                
                Text(settings.betPresetsUsePercent ? "\(Int(value))%" : "$\(Int(value))")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.white.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
        .alert("Edit Preset \(index)", isPresented: Binding(
            get: { editingPreset == index },
            set: { if !$0 { editingPreset = nil } }
        )) {
            TextField(settings.betPresetsUsePercent ? "Percentage" : "Amount", text: $tempValue)
                .keyboardType(.numberPad)
            
            Button("Cancel", role: .cancel) {
                editingPreset = nil
            }
            
            Button("Save") {
                if let newValue = Double(tempValue), newValue > 0 {
                    withAnimation {
                        onUpdate(min(newValue, settings.betPresetsUsePercent ? 100 : 10000))
                    }
                    HapticManager.shared.buttonPress()
                }
                editingPreset = nil
            }
        } message: {
            Text(settings.betPresetsUsePercent 
                 ? "Enter a percentage (1-100)"
                 : "Enter a dollar amount")
        }
    }
}

// MARK: - Preview
#Preview {
    SettingsView()
}

