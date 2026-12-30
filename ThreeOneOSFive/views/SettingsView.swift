import SwiftUI
import UIKit

struct SettingsView: View {
    var isEmbedded = false
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    @StateObject private var fpsCounter = AppFPSCounter()
    @AppStorage("menuTheme") private var selectedTheme = "red"

    init(isEmbedded: Bool = false) {
        self.isEmbedded = isEmbedded
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    infoCard(
                        icon: "iphone",
                        title: "Status do dispositivo",
                        value: appState.isSupported ? "Compatível" : "Incompatível",
                        detail: "\(AppInfo.displayMachineName) • iOS \(AppInfo.osVersion)",
                        valueColor: appState.isSupported ? .green : .red
                    )
                    infoCard(icon: "speedometer", title: "FPS", value: fpsCounter.value.map { "\($0) FPS" } ?? "—", detail: "FPS desta tela • tempo real")
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        infoCard(icon: "clock.fill", title: "Horário de Brasília", value: brasiliaTime(context.date), detail: "America/Sao_Paulo")
                    }
                    infoCard(icon: "iphone", title: "Dispositivo", value: AppInfo.displayMachineName, detail: "iOS \(AppInfo.osVersion)")
                    themeCard
                    languageCard
                    versionsCard
                    Text("Cleitin Cheats • v\(appVersion)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.45))
                        .padding(.top, 4)
                }
                .padding(16)
            }
            .background(Color(red: 0.055, green: 0.05, blue: 0.06).ignoresSafeArea())
            .tint(AppTheme.accent)
            .navigationTitle("Configurações")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !isEmbedded {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Concluir") { dismiss() }.foregroundStyle(AppTheme.accent)
                    }
                }
            }
            .onAppear { fpsCounter.start() }
            .onDisappear { fpsCounter.stop() }
        }
        .preferredColorScheme(.dark)
    }

    private func infoCard(icon: String, title: String, value: String, detail: String, valueColor: Color = .white) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(AppTheme.accent)
                .frame(width: 54, height: 54)
                .background(AppTheme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(0.62))
                Text(value).font(.system(size: 21, weight: .bold)).foregroundStyle(valueColor).lineLimit(1).minimumScaleFactor(0.75)
                Text(detail).font(.system(size: 13)).foregroundStyle(.white.opacity(0.42)).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(AppTheme.accent.opacity(0.22), lineWidth: 1))
    }

    private var languageCard: some View {
        HStack(spacing: 14) {
            Image(systemName: "character.book.closed.fill")
                .font(.system(size: 19, weight: .bold)).foregroundStyle(AppTheme.accent)
                .frame(width: 54, height: 54).background(AppTheme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
            VStack(alignment: .leading, spacing: 7) {
                Text("Idioma").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white.opacity(0.62))
                Text("Português").font(.system(size: 21, weight: .bold)).foregroundStyle(.white)
                Text("Idioma do aplicativo").font(.system(size: 13)).foregroundStyle(.white.opacity(0.42))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(AppTheme.accent.opacity(0.22), lineWidth: 1))
    }

    private var themeCard: some View {
        Menu {
            themeChoice("Vermelho", value: "red")
            themeChoice("Verde", value: "green")
            themeChoice("Cinza", value: "gray")
        } label: {
            infoCard(
                icon: "paintpalette.fill",
                title: "Tema do menu",
                value: themeName,
                detail: "Toque para escolher uma cor"
            )
            .overlay(alignment: .trailing) {
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(AppTheme.accent)
                    .padding(.trailing, 19)
            }
        }
        .buttonStyle(.plain)
    }

    private func themeChoice(_ title: String, value: String) -> some View {
        Button {
            selectedTheme = value
        } label: {
            if selectedTheme == value {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }

    private var themeName: String {
        switch selectedTheme {
        case "green": return "Verde"
        case "gray": return "Cinza"
        default: return "Vermelho"
        }
    }

    private var versionsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Versões verificadas").font(.headline).foregroundStyle(.white)
            LabeledContent("Status deste iOS", value: appState.isSupported ? "Suportado" : "Não suportado").foregroundStyle(.white)
            LabeledContent("iOS 17", value: ExploitSupportPolicy.verifiedIOS17Range).foregroundStyle(.white)
            LabeledContent("iOS 18", value: ExploitSupportPolicy.verifiedIOS18Range).foregroundStyle(.white)
            LabeledContent("iOS 26", value: ExploitSupportPolicy.verifiedIOS26Range).foregroundStyle(.white)
            LabeledContent("iOS 27", value: ExploitSupportPolicy.verifiedIOS27Range).foregroundStyle(.white)
            Text("Somente as versões e compilações listadas estão verificadas.")
                .font(.caption).foregroundStyle(.white.opacity(0.48))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(AppTheme.accent.opacity(0.22), lineWidth: 1))
    }

    private func brasiliaTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "pt_BR")
        formatter.timeZone = TimeZone(identifier: "America/Sao_Paulo") ?? .current
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "AppReleaseDisplayVersion") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? "1.0"
    }
}

private final class AppFPSCounter: NSObject, ObservableObject {
    @Published private(set) var value: Int?
    private var displayLink: CADisplayLink?
    private var frameCount = 0
    private var startTime: CFTimeInterval = 0

    func start() {
        guard displayLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func tick(_ link: CADisplayLink) {
        if startTime == 0 { startTime = link.timestamp; return }
        frameCount += 1
        let elapsed = link.timestamp - startTime
        guard elapsed >= 1 else { return }
        value = Int((Double(frameCount) / elapsed).rounded())
        frameCount = 0
        startTime = link.timestamp
    }
}
