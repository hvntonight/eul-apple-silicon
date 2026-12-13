//
//  PreferenceGeneralView.swift
//  eul
//
//  Created by Gao Sun on 2020/9/12.
//  Copyright © 2020 Gao Sun. All rights reserved.
//

import ServiceManagement
import SharedLibrary
import SwiftUI
import SwiftyJSON

extension Preference {
    struct GeneralView: View {
        @State private var login = SMAppService.mainApp.status
        @State private var loginError: String?

        private func setLogin(_ enable: Bool) {
            let service = SMAppService.mainApp
            loginError = nil
            do {
                if enable {
                    if service.status == .requiresApproval {
                        SMAppService.openSystemSettingsLoginItems()
                    } else if service.status != .enabled {
                        try service.register()
                    }
                } else if service.status != .notRegistered {
                    try service.unregister()
                }
            } catch { loginError = error.localizedDescription }
            login = service.status
        }
        @EnvironmentObject var preference: PreferenceStore

        var body: some View {
            VStack(alignment: .leading) {
                HStack(spacing: 12) {
                    if let version = preference.version {
                        Text("eul \("ui.version".localized()) \(version)")
                            .inlineSection()
                            .fixedSize()
                    }
                    if let url = preference.repoURL {
                        Button(action: {
                            NSWorkspace.shared.open(url)
                        }) {
                            Text("GitHub")
                        }
                        .focusable(false)
                    }
                    Text("Apple Silicon · arm64").secondaryDisplayText()
                }
                Toggle(isOn: Binding(get: { login == .enabled }, set: setLogin)) {
                    Text("ui.launch_at_login".localized()).inlineSection()
                }
                .onAppear { login = SMAppService.mainApp.status }
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    login = SMAppService.mainApp.status
                }
                if let error = loginError { Text(error).font(.caption).foregroundColor(.red) }
                Toggle(isOn: $preference.checkStatusItemVisibility) {
                    Text("ui.check_status_item_visibility".localized())
                        .inlineSection()
                }
            }
            .padding(.vertical, 8)
        }
    }
}