import Foundation
import SwiftUI
import Testing
@testable import Mewt

/// Every popover page and state side by side, for reviewing by eye.
/// Skipped in normal test runs. Set `TEST_RUNNER_MEWT_GALLERY=1` to write
/// PNGs into the app container's tmp dir.
@Suite(
    "Popup gallery",
    .serialized,
    .enabled(if: ProcessInfo.processInfo.environment["MEWT_GALLERY"] != nil)
)
@MainActor
struct PopupGalleryTests {
    private static let outputDir = FileManager.default.temporaryDirectory.appendingPathComponent("MewtGallery")
    private static let names = ["MacBook Pro Microphone", "AirPods Pro", "USB Mic", "Studio Display Microphone",
                                "A Microphone With a Remarkably Long Product Name", "iPhone Microphone"]

    @Test func live() async throws {
        let quiet = makeApp(mics: 1)
        let talking = makeApp(mics: 3)
        talking.isTalkingNow = true
        talking.smoothedAmplitude = 0.35
        let talkKey = makeApp(mics: 3)
        talkKey.toggleMute()
        talkKey.pttDown()
        talkKey.smoothedAmplitude = 0.6
        try await save("1-live", [quiet, talking, talkKey].map { page($0) })
    }

    @Test func muted() async throws {
        let one = makeApp(mics: 1)
        one.toggleMute()
        let three = makeApp(mics: 3)
        three.toggleMute()
        let partly = makeApp(mics: 3, stuck: [2])
        partly.toggleMute()
        try await save("2-muted", [one, three, partly].map { page($0) })
    }

    @Test func problems() async throws {
        let noMic = makeApp(mics: 0)
        let denied = makeApp(mics: 1)
        denied.micPermissionState = .denied
        denied.inputAvailable = false
        let many = makeApp(mics: 6, stuck: [4])
        many.toggleMute()
        try await save("3-problems", [noMic, denied, many].map { page($0) })
    }

    @Test func otherPages() async throws {
        let app = makeApp(mics: 1)
        let newcomer = makeApp(mics: 1, welcomeCompleted: false)
        newcomer.micPermissionState = .notDetermined
        try await save("4-pages", [page(app, .settings), page(app, .support), page(newcomer)])
    }

    @Test func support() async throws {
        let app = makeApp(mics: 1)
        let failed = MockTipBackend()
        failed.loadError = MockTipBackend.Failure()
        let thanked = makeTipStore()
        await thanked.loadProductsIfNeeded()
        await thanked.purchase(thanked.products[0])
        try await save("6-support", [
            page(app, .support), page(app, .support, tips: thanked),
            page(app, .support, tips: TipStore(backend: failed)),
        ])
    }

    @Test func floating() async throws {
        let quiet = makeApp(mics: 1)
        let talking = makeApp(mics: 1)
        talking.smoothedAmplitude = 0.35
        let muted = makeApp(mics: 1)
        muted.toggleMute()
        let partly = makeApp(mics: 2, stuck: [1])
        partly.toggleMute()
        let row = HStack(spacing: 24) {
            ForEach(Array([quiet, talking, muted, partly, makeApp(mics: 0)].enumerated()), id: \.offset) { index, app in
                OverlayContentView(hover: { let hover = OverlayHover(); hover.isInside = index == 1; return hover }())
                    .environment(app)
                    .onAppear { app.overlayVisible = true }
            }
        }
        .padding(16)
        try await save("5-floating", [AnyView(VStack(spacing: 0) {
            row.background(.white)
            row.background(.black)
            row.background(LinearGradient(colors: [.blue, .orange], startPoint: .leading, endPoint: .trailing))
        })])
    }

    /// The menu-bar icon above the popover's cat, on a light and a dark bar.
    @Test func menuBar() async throws {
        let states: [(MicStatus, Bool, Double)] = [
            (.unmuted, true, 0), (.talking, true, 0.1), (.talking, true, 0.24), (.talking, true, 0.7),
            (.muted, true, 0), (.partlyMuted, true, 0), (.unmuted, false, 0),
        ]
        let row = HStack(spacing: 34) {
            ForEach(states.indices, id: \.self) { index in
                let (status, hasMic, amplitude) = states[index]
                let cat = MenuBarCat(status: status, hasMic: hasMic, amplitude: amplitude, reduceMotion: false)
                VStack(spacing: 10) {
                    Image(nsImage: cat.image())
                    VectorPoseView(status: status, amplitude: amplitude, size: 72).opacity(hasMic ? 1 : 0)
                }
            }
        }
        .padding(16)
        try await save("7-menu-bar", [AnyView(VStack(spacing: 0) {
            row.foregroundStyle(.white).background(Theme.ink)
            row.foregroundStyle(.black).background(.white)
        })])
    }

    private func makeApp(mics count: Int, stuck: Set<Int> = [], welcomeCompleted: Bool = true) -> AppState {
        let defaults = UserDefaults(suiteName: "PopupGalleryTests.\(UUID().uuidString)")!
        defaults.set(welcomeCompleted, forKey: "welcome.completed")
        let mute = MockMuteController()
        mute.muteResults = (0..<count).map {
            .stub(stuck.contains($0) ? .failed : .muted, name: Self.names[$0], isDefault: $0 == 0)
        }
        mute.verifyResults = mute.muteResults
        let app = AppState(
            muteController: mute, levelMonitor: MockAudioLevelMonitor(), hotkeys: MockHotkeys(),
            catalog: CharacterCatalog(sources: [SymbolPackSource()], defaultPackId: SymbolPackSource.packId),
            defaults: defaults
        )
        app.micPermissionState = .granted
        app.inputAvailable = true
        app.refreshLiveMics()
        return app
    }

    private func page(_ app: AppState, _ page: ContentView.Page = .main, tips: TipStore? = nil) -> AnyView {
        AnyView(
            ContentView(initialPage: page)
                .environment(app)
                .environment(tips ?? makeTipStore())
                .fixedSize(horizontal: false, vertical: true)
                .clipShape(.rect(cornerRadius: 14))
        )
    }

    private func makeTipStore() -> TipStore {
        let backend = MockTipBackend()
        backend.products = zip(TipStore.productIDs, ["Treat", "Tuna Can", "Cat Tower"]).map {
            TipProduct(id: $0, displayName: $1, displayPrice: "$2.99", price: 2.99)
        }
        return TipStore(backend: backend)
    }

    private func save(_ name: String, _ popups: [AnyView]) async throws {
        let sheet = HStack(alignment: .top, spacing: 20) {
            ForEach(popups.indices, id: \.self) { popups[$0] }
        }
        .fixedSize()
        .scaleEffect(0.85)
        .frame(width: ScreenshotRenderer.canvas.width, height: ScreenshotRenderer.canvas.height)
        .background(Brand.wallpaperBottom)
        let data = try await ScreenshotRenderer.png(of: sheet)
        try FileManager.default.createDirectory(at: Self.outputDir, withIntermediateDirectories: true)
        try data.write(to: Self.outputDir.appendingPathComponent("\(name).png"))
    }
}
