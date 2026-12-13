//
//  AppDelegate.swift
//  eul
//
//  Created by Gao Sun on 2020/6/21.
//  Copyright © 2020 Gao Sun. All rights reserved.
//

import Cocoa
import ServiceManagement
import Combine
import Localize_Swift
import SharedLibrary
import SwiftUI

@main
class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var timer: Timer?
    private var rateChanges: AnyCancellable?
    private var sleeping = false
    private var screenOff = false
    private var lastSystem = -Double.infinity
    private var lastNetwork = -Double.infinity
    private var appearanceCancellable: AnyCancellable?

    private var window: NSWindow?
    private let preferenceStore = SharedStore.preference

    private func preferencesWindow() -> NSWindow {
        if let window { return window }
        let contentView = ContentView()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 300),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false
        )
        window.center()
        window.setFrameAutosaveName("Eul Preferences")
        window.contentView = NSHostingView(rootView: contentView.withGlobalEnvironmentObjects())
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.delegate = self
        window.appearance = preferenceStore.appearanceMode.nsAppearance
        self.window = window
        return window
    }

    func windowWillClose(_: Notification) { window = nil }

    func applicationDidFinishLaunching(_: Notification) {
        if CommandLine.arguments.contains("--enable-login"),
           [SMAppService.Status.notRegistered, .notFound].contains(SMAppService.mainApp.status) {
            do { try SMAppService.mainApp.register() }
            catch { NSLog("eul: login registration failed: %@", error.localizedDescription) }
        }

        SmcControl.shared.subscribe()
        StatusBarManager.shared.checkVisibilityIfNeeded()
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.didWakeNotification,
                     NSWorkspace.screensDidSleepNotification, NSWorkspace.screensDidWakeNotification] {
            center.addObserver(self, selector: #selector(powerChanged(_:)), name: name, object: nil)
        }
        appearanceCancellable = preferenceStore.$appearanceMode.sink { [weak self] mode in
            self?.window?.appearance = mode.nsAppearance
        }
        rateChanges = preferenceStore.$smcRefreshRate.combineLatest(preferenceStore.$networkRefreshRate)
            .dropFirst().receive(on: DispatchQueue.main).sink { [weak self] _ in self?.schedule() }
        schedule()
        if CommandLine.arguments.contains("--diagnose") {
            Timer.scheduledTimer(withTimeInterval: 7, repeats: false) { [weak self] _ in self?.diagnose() }
        }
    }

    // An explicit, one-shot local smoke test; normal launches do not log samples.
    private func diagnose() {
        let width = StatusBarManager.shared.visibleWidth
        var report: [String: Any] = [
            "visible": width > 0, "width": width, "samples": SharedStore.cpu.usageHistory.count,
            "cpu": SharedStore.cpu.usage ?? -1, "memory": SharedStore.memory.usedPercentage,
            "networkInterval": preferenceStore.networkRefreshRate, "systemInterval": preferenceStore.smcRefreshRate,
            "in": SharedStore.network.inSpeedInByte, "out": SharedStore.network.outSpeedInByte,
            "components": SharedStore.components.activeComponents.map { $0.rawValue },
            "top": preferenceStore.showCPUTopActivities || preferenceStore.showRAMTopActivities || preferenceStore.showNetworkTopActivities,
            "login": SMAppService.mainApp.status == .enabled,
            "loginStatus": SMAppService.mainApp.status.rawValue,
            "fanRPM": SharedStore.fan.fans.compactMap { $0.currentSpeed }
        ]
        report["temperature"] = SharedStore.cpu.temp
        report["gpu"] = GPU.getInfo()?.first?.usagePercentage
        powerChanged(Notification(name: NSWorkspace.screensDidSleepNotification))
        report["paused"] = timer == nil
        powerChanged(Notification(name: NSWorkspace.screensDidWakeNotification))
        report["resumed"] = timer?.isValid == true
        if let json = try? JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]) {
            FileHandle.standardOutput.write(json + Data([10]))
        }
        NSApp.terminate(nil)
    }

    func applicationShouldTerminate(_: NSApplication) -> NSApplication.TerminateReply {
        print("🤚 should terminate")
        SmcControl.shared.close()
        return .terminateNow
    }

    @objc private func powerChanged(_ notification: Notification) {
        switch notification.name {
        case NSWorkspace.willSleepNotification: sleeping = true
        case NSWorkspace.didWakeNotification: sleeping = false
        case NSWorkspace.screensDidSleepNotification: screenOff = true
        case NSWorkspace.screensDidWakeNotification: screenOff = false
        default: return
        }
        if sleeping || screenOff {
            timer?.invalidate()
            timer = nil
        } else if timer == nil {
            lastSystem = -.infinity
            lastNetwork = -.infinity
            SharedStore.network.reset()
            schedule()
        }
    }

    // One coalescible, one-shot timer for both independently configurable rates.
    private func schedule() {
        timer?.invalidate()
        guard !sleeping, !screenOff else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let system = Double(max(1, preferenceStore.smcRefreshRate))
        let network = Double(max(1, preferenceStore.networkRefreshRate))
        if now - lastSystem >= system - 0.01 {
            lastSystem = now
            NotificationCenter.default.post(name: .SMCShouldRefresh, object: nil)
        }
        if now - lastNetwork >= network - 0.01 {
            lastNetwork = now
            NotificationCenter.default.post(name: .NetworkShouldRefresh, object: nil)
        }
        let delay = max(0.1, min(lastSystem + system, lastNetwork + network) - now)
        let tick = Timer(timeInterval: delay, repeats: false) { [weak self] _ in self?.schedule() }
        tick.tolerance = delay * 0.1
        RunLoop.main.add(tick, forMode: .common)
        timer = tick
    }
}

// MARK: Static Methods

extension AppDelegate {
    static var statusBarHeight: CGFloat {
        NSStatusBar.system.thickness
    }

    static func openPreferences() {
        (NSApp.delegate as! AppDelegate).preferencesWindow().makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        NotificationCenter.default.post(name: .StatusBarMenuShouldClose, object: nil)
    }

    static func quit() {
        NSApplication.shared.terminate(self)
    }
}
