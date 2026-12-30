import SwiftUI
import UIKit
import AVFoundation

private enum RootSection: Equatable {
    case home
    case external
    case settings
}

private enum AppBranding {
    static let appName = "Cleitin Cheats"
    static let ownerName = "Cleitin Cheats"
    static let externalOwnerName = "Cleitin Cheats"
    static let channelTitle = "DISCORD"
    static let channelURL = "https://discord.gg/PUw7JAgMxg"
}

private struct BundledPatchSlot: Identifiable {
    let id: String
    let filename: String
    let label: String
    let target: String
    let option: String
    let order: Int
}

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var appState: AppState
    @State private var showCleaner = false
    @State private var selectedSection: RootSection = .home
    @StateObject private var patchStore = PatchProjectStore()
    @State private var patchOperationBusy = false
    @State private var patchMessage = "PRONTO — SELECIONE UMA OPÇÃO"
    @State private var bundledPatchStates: [String: Bool] = [:]
    @State private var selectedOption = "1"
    @State private var activeSlotID: String?

    private static let bundledSlots: [BundledPatchSlot] = [
        .init(id: "normal-hs-alto", filename: "Cryptroic File (6).3105", label: "HS ALTO", target: "FREE FIRE • NORMAL", option: "1", order: 1),
        .init(id: "normal-hs-alto-antena", filename: "Cryptroic File (14).3105", label: "HS ALTO + ANTENA", target: "FREE FIRE • NORMAL", option: "1", order: 2),
        .init(id: "normal-hs-pescoco", filename: "Cryptroic File (7).3105", label: "HS PESCOÇO", target: "FREE FIRE • NORMAL", option: "1", order: 3),
        .init(id: "normal-aim-linha", filename: "Cryptroic File (16).3105", label: "AIM + LINHA", target: "FREE FIRE • NORMAL", option: "1", order: 4),
        .init(id: "normal-aim-100", filename: "AIMFFTH.3105", label: "AIM 100%", target: "FREE FIRE • NORMAL", option: "1", order: 5),
        .init(id: "normal-144-fps", filename: "Cryptroic File (15).3105", label: "144 FPS", target: "FREE FIRE • NORMAL", option: "1", order: 6),
        .init(id: "normal-hs-pescoco-antena", filename: "HS NECK + ANTENA.3105", label: "HS PESCOÇO + ANTENA", target: "FREE FIRE • NORMAL", option: "1", order: 7),
        .init(id: "normal-aim-drag", filename: "DRAG.3105", label: "AIM DRAG", target: "FREE FIRE • NORMAL", option: "1", order: 8),
        .init(id: "normal-hs-peito-antena", filename: "AIM BODY + ANTENA.3105", label: "HS PEITO + ANTENA", target: "FREE FIRE • NORMAL", option: "1", order: 9),
        .init(id: "max-hs-alto", filename: "OGIOS File (6).3105", label: "HS ALTO", target: "FREE FIRE • MAX", option: "2", order: 10),
        .init(id: "max-hs-pescoco", filename: "OGIOS File (7).3105", label: "HS PESCOÇO", target: "FREE FIRE • MAX", option: "2", order: 11),
        .init(id: "max-aim-linha", filename: "OGIOS File (16).3105", label: "AIM + LINHA", target: "FREE FIRE • MAX", option: "2", order: 12),
        .init(id: "max-aim-100", filename: "AIMFFM.3105", label: "AIM 100%", target: "FREE FIRE • MAX", option: "2", order: 13)
    ]

    var body: some View {
        ZStack {
            AnimatedHyperBackdrop()
                .ignoresSafeArea()

            VStack(spacing: 0) {
                Group {
                    switch selectedSection {
                    case .home:
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 18) {
                                brandHeader
                                devicePanel
                                footerStatus
                                developerCredits
                            }
                            .padding(.horizontal, 18)
                            .padding(.top, 18)
                            .padding(.bottom, 24)
                        }
                    case .external:
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 18) {
                                externalHeader
                                patchOptions
                                gameLaunchPanel
                            }
                            .padding(.horizontal, 18)
                            .padding(.top, 18)
                            .padding(.bottom, 24)
                        }
                    case .settings:
                        SettingsView(isEmbedded: true)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                bottomNavigation
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showCleaner) {
            CleanerView()
        }
        .sheet(item: $patchStore.passwordRequest, onDismiss: patchStore.cancelUnlock) { _ in
            PatchUnlockPrompt(store: patchStore)
        }
        .onAppear {
            syncPatchStates()
        }
        .onChange(of: scenePhase) { phase in
            guard phase == .active, !patchOperationBusy else { return }
            syncPatchStates()
            patchMessage = "PRONTO — SELECIONE UMA OPÇÃO"
        }
    }

    private var brandHeader: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(AppBranding.appName)
                    .font(.system(size: 25, weight: .black, design: .rounded))
                    .tracking(3)
                    .foregroundStyle(.white)
                Text("CENTRAL DE CONTROLE")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.7)
                    .foregroundStyle(AppTheme.accent)
            }

            Spacer()
        }
    }

    private var externalHeader: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                panelTitle("EXTERNAL • \(AppBranding.externalOwnerName)", icon: "square.stack.3d.up.fill")
                Text("Opçoes External ")
                    .font(.system(size: 21, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
            }
            Spacer(minLength: 8)
            Image(systemName: "square.stack.3d.up.fill")
                .font(.system(size: 25, weight: .bold))
                .foregroundStyle(AppTheme.accent)
                .frame(width: 62, height: 62)
                .background(AppTheme.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppTheme.accent.opacity(0.30), lineWidth: 1))
    }

    private var bottomNavigation: some View {
        HStack(spacing: 8) {
            navigationButton("Início", icon: "house.fill", section: .home)
            navigationButton("Externo", icon: "square.stack.3d.up.fill", section: .external)
            navigationButton("Configurações", icon: "gearshape.fill", section: .settings)
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background {
            Color.black.opacity(0.96)
                .overlay(alignment: .top) {
                    Rectangle().fill(AppTheme.accent.opacity(0.24)).frame(height: 1)
                }
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func navigationButton(_ title: String, icon: String, section: RootSection) -> some View {
        let isSelected = selectedSection == section
        return Button {
            selectedSection = section
        } label: {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 18, weight: .semibold))
                Text(title).font(.system(size: 10, weight: .bold, design: .rounded))
            }
            .foregroundStyle(isSelected ? AppTheme.accent : .white.opacity(0.58))
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var devicePanel: some View {
        VStack(spacing: 0) {
            panelTitle("STATUS DO DISPOSITIVO", icon: "shield.lefthalf.filled")
            statusRow(icon: "apple.logo", title: "iOS", value: AppInfo.osVersion, color: AppTheme.secondaryAccent)
            statusRow(icon: "iphone", title: "Dispositivo", value: AppInfo.displayMachineName, color: AppTheme.secondaryAccent)
            statusRow(icon: "checkmark.seal.fill", title: "Compatibilidade", value: appState.isSupported ? "COMPATÍVEL" : "INCOMPATÍVEL", color: appState.isSupported ? .green : .red)
        }
        .padding(16)
        .background(Color.black.opacity(0.42), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(AppTheme.accent.opacity(0.38), lineWidth: 1))
    }

    private var patchOptions: some View {
        let slots = bundledSlotsForSelectedOption
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                panelTitle("OPÇÕES DE PATCH", icon: "bolt.fill")
                Spacer()
                Text("SELECIONE PARA ATIVAR")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.45))
            }

            HStack(spacing: 10) {
                optionTab("Free Fire Normal", option: "1", color: AppTheme.accent)
                optionTab("Free Fire Max", option: "2", color: AppTheme.secondaryAccent)
            }

            LazyVGrid(columns: patchGridColumns, spacing: 10) {
                ForEach(slots) { slot in
                    bundledPatchCard(slot)
                }
            }
            .transition(.opacity)

            HStack(spacing: 8) {
                Circle().fill(patchMessage.localizedCaseInsensitiveContains("concluída") ? .green : AppTheme.accent).frame(width: 7, height: 7)
                Text(patchOperationBusy ? "PROCESSANDO…" : patchMessage)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(8)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.black.opacity(0.34), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var patchGridColumns: [GridItem] {
        [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
    }

    private var bundledSlotsForSelectedOption: [BundledPatchSlot] {
        Self.bundledSlots
            .filter { $0.option == selectedOption }
            .sorted { $0.order < $1.order }
    }

    private func optionTab(_ title: String, option: String, color: Color) -> some View {
        let selected = selectedOption == option
        return Button {
            selectedOption = option
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .black, design: .rounded))
                .foregroundStyle(selected ? .white : .white.opacity(0.58))
                .frame(maxWidth: .infinity, minHeight: 42)
                .background(selected ? color.opacity(0.25) : Color.black.opacity(0.30), in: Capsule())
                .overlay(Capsule().stroke(selected ? color.opacity(0.9) : color.opacity(0.28), lineWidth: selected ? 1.5 : 1))
        }
        .buttonStyle(.plain)
    }

    private func bundledPatchCard(_ slot: BundledPatchSlot) -> some View {
        PatchOptionCard(
            name: slot.label,
            target: slot.target,
            color: slot.option == "2" ? AppTheme.secondaryAccent : AppTheme.accent,
            isEnabled: bundledPatchStates[slot.id] ?? false,
            isBusy: patchOperationBusy,
            isLoading: activeSlotID == slot.id
        ) {
            toggleBundledPatch(slot)
        }
    }

    private var gameLaunchPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            panelTitle("ABRIR APLICATIVO", icon: "arrow.up.forward.app.fill")
            HStack(spacing: 12) {
                launchButton(title: "FF NORMAL", subtitle: "Free Fire Normal", color: AppTheme.accent, scheme: "freefireth")
                launchButton(title: "FF MAX", subtitle: "Free Fire Max", color: AppTheme.secondaryAccent, scheme: "freefiremax")
            }
            Button {
                showCleaner = true
            } label: {
                Label("Limpar cache e temporários", systemImage: "trash.slash.fill")
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Color.black.opacity(0.40), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(AppTheme.accent.opacity(0.52), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Abrir limpeza de cache e arquivos temporários")
        }
    }

    private func launchButton(title: String, subtitle: String, color: Color, scheme: String) -> some View {
        Button { openGame(scheme: scheme) } label: {
            VStack(alignment: .leading, spacing: 7) {
                Image(systemName: "arrow.up.right.square.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.system(size: 13, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.5))
            }
            .frame(maxWidth: .infinity, minHeight: 82, alignment: .leading)
            .padding(.horizontal, 14)
            .background(Color.black.opacity(0.40), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(color.opacity(0.38), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func lockedLaunchButton(title: String, subtitle: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Image(systemName: "lock.fill")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(color.opacity(0.72))
            Text(title)
                .font(.system(size: 13, weight: .black, design: .rounded))
                .foregroundStyle(.white.opacity(0.72))
            Text(subtitle)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(color.opacity(0.72))
        }
        .frame(maxWidth: .infinity, minHeight: 82, alignment: .leading)
        .padding(.horizontal, 14)
        .background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(color.opacity(0.24), lineWidth: 1))
        .opacity(0.72)
        .accessibilityLabel("FF MAX locked, coming soon")
    }

    private var footerStatus: some View {
        HStack(spacing: 10) {
            Circle().fill(.green).frame(width: 9, height: 9).shadow(color: .green, radius: 6)
            Text("SISTEMA PRONTO")
                .font(.system(size: 10, weight: .black, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.72))
            Spacer()
            Text("\(AppBranding.ownerName) • PRONTO")
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(AppTheme.accent.opacity(0.8))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .background(Color.black.opacity(0.45), in: Capsule())
        .overlay(Capsule().stroke(AppTheme.accent.opacity(0.2), lineWidth: 1))
    }

    private var developerCredits: some View {
        VStack(spacing: 10) {
            Text("Desenvolvido por \(AppBranding.ownerName)")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.72))
                .multilineTextAlignment(.center)

            Text("CANAIS")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(AppTheme.secondaryAccent.opacity(0.85))

            HStack(spacing: 10) {
                channelButton(title: AppBranding.channelTitle, url: AppBranding.channelURL)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    private func channelButton(title: String, url: String) -> some View {
        Button {
            guard let destination = URL(string: url) else { return }
            UIApplication.shared.open(destination)
        } label: {
            Label(title, systemImage: "paperplane.fill")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(AppTheme.accent.opacity(0.18), in: Capsule())
                .overlay(Capsule().stroke(AppTheme.accent.opacity(0.42), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func panelTitle(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(size: 12, weight: .black, design: .rounded))
            .tracking(1.4)
            .foregroundStyle(AppTheme.accent)
    }

    private func statusRow(icon: String, title: String, value: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 17, weight: .bold)).foregroundStyle(color).frame(width: 24)
            Text(title).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.58))
            Spacer()
            Text(value).font(.system(size: 14, weight: .black, design: .rounded)).foregroundStyle(.white)
        }
        .padding(.top, 14)
    }

    private func syncPatchStates() {
        syncBundledPatchStates()
    }

    private func syncBundledPatchStates() {
        var states: [String: Bool] = [:]
        for slot in Self.bundledSlots {
            guard let item = bundledItem(for: slot) else {
                states[slot.id] = false
                continue
            }
            states[slot.id] = DevicePatchService.latestReceipt(projectID: item.id) != nil
        }
        bundledPatchStates = states
    }

    private func bundledItem(for slot: BundledPatchSlot) -> PatchLibraryItem? {
        patchStore.items.first {
            $0.packageURL.lastPathComponent.caseInsensitiveCompare(slot.filename) == .orderedSame
        }
    }

    private func patchFailureMessage(_ error: Error) -> String {
        let diagnostic = ContainerStore.lastContainerResolutionDiagnostic
        if case PatchPackageError.targetAppUnavailable = error {
            return diagnostic.isEmpty
                ? "FALHA — SEM ACESSO AO CONTAINER DO FREE FIRE"
                : "FALHA — SEM ACESSO AO FREE FIRE [\(diagnostic)]"
        }
        if case PatchPackageError.applyFailed = error {
            return diagnostic.isEmpty
                ? "FALHA — NÃO FOI POSSÍVEL GRAVAR NO FREE FIRE"
                : "FALHA — GRAVAÇÃO NEGADA [\(diagnostic)]"
        }
        return "FALHA — \(String(describing: error))"
    }

    private func toggleBundledPatch(_ slot: BundledPatchSlot) {
        guard !patchOperationBusy else { return }
        guard let item = bundledItem(for: slot), let project = item.project else {
            patchMessage = "ERRO — PACOTE \(slot.label) INDISPONÍVEL"
            return
        }
        let projectID = item.id
        let currentlyEnabled = bundledPatchStates[slot.id] ?? false

        if currentlyEnabled {
            guard let receipt = DevicePatchService.latestReceipt(projectID: projectID) else {
                bundledPatchStates[slot.id] = false
                patchMessage = "DESATIVADO — NENHUMA OPÇÃO ATIVA"
                return
            }
            patchOperationBusy = true
            activeSlotID = slot.id
            patchMessage = "PROCESSANDO — \(slot.label)"
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try DevicePatchService.restore(receipt: receipt)
                    DispatchQueue.main.async {
                        self.bundledPatchStates[slot.id] = false
                        self.patchMessage = "Restauração concluída — \(slot.label)"
                        self.patchOperationBusy = false
                        self.activeSlotID = nil
                        PatchAudioFeedback.originalRestored()
                    }
                } catch {
                    DispatchQueue.main.async {
                        self.bundledPatchStates[slot.id] = DevicePatchService.latestReceipt(projectID: projectID) != nil
                        self.patchMessage = self.patchFailureMessage(error)
                        self.patchOperationBusy = false
                        self.activeSlotID = nil
                    }
                }
            }
            return
        }

        let expectedBundleID = slot.option == "2" ? "com.dts.freefiremax" : "com.dts.freefireth"
        guard !project.allBundleIdentifiers.isEmpty,
              project.allBundleIdentifiers.allSatisfy({
                  $0.caseInsensitiveCompare(expectedBundleID) == .orderedSame
              }) else {
            patchMessage = "FALHA — PACOTE NÃO COMPATÍVEL COM ESTE JOGO"
            return
        }

        patchOperationBusy = true
        activeSlotID = slot.id
        patchMessage = "PROCESSANDO — \(slot.label)"
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                _ = try DevicePatchService.apply(project: project)
                DispatchQueue.main.async {
                    self.bundledPatchStates[slot.id] = true
                    self.patchMessage = "Aplicação concluída — \(slot.label)"
                    self.patchOperationBusy = false
                    self.activeSlotID = nil
                    PatchAudioFeedback.bypassActivated()
                }
            } catch {
                DispatchQueue.main.async {
                    self.bundledPatchStates[slot.id] = DevicePatchService.latestReceipt(projectID: projectID) != nil
                    self.patchMessage = self.patchFailureMessage(error)
                    self.patchOperationBusy = false
                    self.activeSlotID = nil
                }
            }
        }
    }

    private func openGame(scheme: String) {
        guard let url = URL(string: "\(scheme)://") else { return }
        UIApplication.shared.open(url, options: [:]) { success in
            log("launch: \(scheme) success=\(success)")
        }
    }
}

private struct PatchOptionCard: View {
    let name: String
    let target: String
    let color: Color
    let isEnabled: Bool
    let isBusy: Bool
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    if isLoading {
                        ProgressView().controlSize(.small).tint(color)
                    } else {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 16, weight: .black))
                            .foregroundStyle(color)
                    }
                    Spacer()
                    Text(isLoading ? "CARREGANDO" : isBusy ? "AGUARDE" : isEnabled ? "ON" : "OFF")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(isEnabled ? .green : .white.opacity(0.58))
                }
                Text(name)
                    .font(.system(size: 17, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.78)
                Text(target)
                    .font(.system(size: 10, weight: .black, design: .rounded))
                    .tracking(1.3)
                    .foregroundStyle(color)
                HStack(spacing: 7) {
                    Circle().fill(isEnabled ? Color.green : Color.white.opacity(0.25)).frame(width: 8, height: 8)
                    Text(isEnabled ? "ARQUIVOS APLICADOS" : isLoading ? "BAIXANDO PACOTE" : "APLICAR ARQUIVOS")
                        .font(.system(size: 9, weight: .black, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 142, alignment: .leading)
            .padding(14)
            .background(Color.black.opacity(0.52), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(isEnabled ? color.opacity(0.85) : color.opacity(0.28), lineWidth: isEnabled ? 1.5 : 1))
            .shadow(color: isEnabled ? color.opacity(0.20) : .clear, radius: 12)
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .opacity(isBusy ? 0.55 : 1)
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: isEnabled)
        .accessibilityLabel("\(name), \(target), \(isEnabled ? "On" : "Off")")
    }
}

private enum PatchAudioFeedback {
    private static let synthesizer = AVSpeechSynthesizer()
    static func bypassActivated() { speak("") }
    static func originalRestored() { speak("") }
    private static func speak(_ message: String) {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true, options: [])
        synthesizer.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: message)
        let voices = AVSpeechSynthesisVoice.speechVoices()
        utterance.voice = voices.first(where: {
            ($0.language.hasPrefix("pt-BR") || $0.language.hasPrefix("pt-PT") || $0.language.hasPrefix("pt")) && $0.gender == .female && $0.quality == .enhanced
        }) ?? voices.first(where: {
            $0.language.hasPrefix("pt-BR") || $0.language.hasPrefix("pt-PT") || $0.language.hasPrefix("pt")
        }) ?? AVSpeechSynthesisVoice(language: "pt-BR")
        utterance.rate = 0.43
        utterance.pitchMultiplier = 1.10
        utterance.volume = 0.90
        synthesizer.speak(utterance)
    }
}

private struct PatchUnlockPrompt: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: PatchProjectStore
    @State private var password = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Package password", text: $password)
                        .textContentType(.password)
                        .submitLabel(.done)
                        .onSubmit(unlock)
                        .onChange(of: password) { _ in store.clearUnlockError() }
                    if let errorKey = store.unlockErrorKey {
                        Text(AppLanguage.english.text(errorKey))
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                } footer: {
                    Text("Enter the password once to unlock this OGIOS package on this device.")
                }
            }
            .navigationTitle("Unlock package")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Unlock", action: unlock)
                        .disabled(password.isEmpty || store.isBusy)
                }
            }
        }
    }

    private func unlock() {
        guard !password.isEmpty else { return }
        store.unlock(password: password)
    }
}

struct AnimatedHyperBackdrop: View {
    var body: some View {
        ZStack {
            AppTheme.pageBackground
            LinearGradient(
                colors: [
                    Color.white.opacity(0.025),
                    Color.clear,
                    Color.white.opacity(0.012)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            GridOverlay()
        }
    }
}

private struct GridOverlay: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            let spacing: CGFloat = 44
            stride(from: CGFloat(0), through: size.width, by: spacing).forEach { x in
                path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
            }
            stride(from: CGFloat(0), through: size.height, by: spacing).forEach { y in
                path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
            }
            context.stroke(path, with: .color(.white.opacity(0.018)), lineWidth: 1)
        }
    }
}
