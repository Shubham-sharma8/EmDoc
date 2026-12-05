#if os(macOS)
import SwiftUI
import AppKit
import Combine

public struct AppUpdateModalView: View {
    @ObservedObject var updateService: AppUpdateService = .shared
    @Environment(\.dismiss) private var dismiss
    
    public init() {}
    
    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(alignment: .top, spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color.blue, Color.purple],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 58, height: 58)
                        .shadow(color: Color.blue.opacity(0.3), radius: 8, x: 0, y: 4)
                    
                    Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                        .font(.system(size: 30))
                        .foregroundColor(.white)
                }
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Software Update")
                        .font(.system(size: 18, weight: .bold))
                    
                    switch updateService.updateStatus {
                    case .checking:
                        Text("Checking for updates on GitHub...")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    case .upToDate(let ver):
                        Text("EmDoc is up to date (v\(ver))")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(.green)
                    case .updateAvailable(let info):
                        Text("New version available: \(info.versionTag)")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.accentColor)
                    case .downloading(let progress, _, _):
                        Text("Downloading update... \(Int(progress * 100))%")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    case .preparingInstall:
                        Text("Extracting and preparing update...")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    case .readyToRelaunch:
                        Text("Update ready to install!")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.green)
                    case .error(let msg):
                        Text("Update Error: \(msg)")
                            .font(.system(size: 12))
                            .foregroundColor(.red)
                    case .idle:
                        Text("Current Version: v\(updateService.currentVersion)")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
            }
            .padding(20)
            
            Divider()
            
            // Content Body
            VStack(alignment: .leading, spacing: 14) {
                switch updateService.updateStatus {
                case .checking:
                    VStack(spacing: 12) {
                        ProgressView()
                            .scaleEffect(0.9)
                        Text("Connecting to GitHub Releases...")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.vertical, 30)
                    
                case .upToDate(let ver):
                    VStack(spacing: 10) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 40))
                            .foregroundColor(.green)
                        Text("You're on the latest version")
                            .font(.system(size: 14, weight: .semibold))
                        Text("EmDoc v\(ver) is currently the newest version available.")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.vertical, 24)
                    
                case .updateAvailable(let info):
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(info.title)
                                .font(.system(size: 14, weight: .bold))
                            Spacer()
                            Text(info.versionTag)
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.12))
                                .foregroundColor(.accentColor)
                                .cornerRadius(4)
                        }
                        
                        Text("Release Notes:")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)
                        
                        ScrollView {
                            Text(info.releaseNotes.isEmpty ? "No release notes provided." : info.releaseNotes)
                                .font(.system(size: 12))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                        }
                        .frame(height: 120)
                        .background(Color(NSColor.textBackgroundColor))
                        .cornerRadius(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color(NSColor.separatorColor), lineWidth: 1)
                        )
                    }
                    
                case .downloading(let progress, let downloaded, let total):
                    VStack(alignment: .leading, spacing: 10) {
                        ProgressView(value: progress, total: 1.0)
                            .progressViewStyle(.linear)
                        
                        HStack {
                            Text("\(formatBytes(downloaded)) of \(formatBytes(total))")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.secondary)
                            Spacer()
                            Text("\(Int(progress * 100))%")
                                .font(.system(size: 11, weight: .bold))
                        }
                        
                        Text("The update package will automatically mount and update EmDoc.")
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 20)
                    
                case .preparingInstall:
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Mounting installer package...")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.vertical, 30)
                    
                case .readyToRelaunch:
                    VStack(spacing: 10) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 38))
                            .foregroundColor(.blue)
                        Text("Ready to Install")
                            .font(.system(size: 14, weight: .bold))
                        Text("Click 'Relaunch & Install' below to replace EmDoc and reopen automatically.")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.vertical, 20)
                    
                case .error(let msg):
                    VStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 32))
                            .foregroundColor(.orange)
                        Text("Check Failed")
                            .font(.system(size: 13, weight: .bold))
                        Text(msg)
                            .font(.system(size: 11))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.vertical, 20)
                    
                case .idle:
                    Text("Check for updates to ensure you have the latest features and security improvements.")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                        .padding(.vertical, 20)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            
            Divider()
            
            // Footer Action Buttons
            HStack {
                Toggle("Auto-check on launch", isOn: $updateService.autoCheckUpdates)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                
                Spacer()
                
                switch updateService.updateStatus {
                case .checking:
                    Button("Cancel") {
                        dismiss()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    
                case .upToDate:
                    Button("OK") {
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    
                case .updateAvailable(let info):
                    Button("Later") {
                        dismiss()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    
                    Button("Download & Install") {
                        updateService.startDownload(release: info)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    
                case .downloading:
                    Button("Cancel Download") {
                        updateService.cancelDownload()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    
                case .preparingInstall:
                    EmptyView()
                    
                case .readyToRelaunch:
                    Button("Later") {
                        dismiss()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    
                    Button("Relaunch & Install") {
                        updateService.applyUpdateAndRelaunch()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    
                case .error:
                    Button("Close") {
                        dismiss()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    
                    Button("Try Again") {
                        updateService.checkForUpdates(silent: false)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    
                case .idle:
                    Button("Check Now") {
                        updateService.checkForUpdates(silent: false)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
        }
        .frame(width: 460, height: 320)
    }
    
    private func formatBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useKB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}
#endif
