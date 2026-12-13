"""Regression and packaging checks for the local arm64 menu-bar build."""
import pathlib, plistlib, subprocess, unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]

def source(path):
    return (ROOT / 'eul' / path).read_text()

class LocalBuild(unittest.TestCase):
    def test_menu_only_target(self):
        project = plistlib.loads(subprocess.check_output(['plutil','-convert','xml1','-o','-',str(ROOT / 'eul.xcodeproj/project.pbxproj')]))['objects']
        app = next(obj for obj in project.values() if obj['isa'] == 'PBXNativeTarget' and obj['name'] == 'eul')
        self.assertEqual([project[project[d]['target']]['name'] for d in app['dependencies']], ['SharedLibrary'])
        for key in app['buildPhases']:
            phase = project[key]
            self.assertNotEqual(phase['isa'], 'PBXShellScriptBuildPhase')
            for entry in phase['files']:
                f = project[entry]
                if 'fileRef' in f:
                    self.assertNotIn(project[f['fileRef']].get('path',''), ['SelfUpdate.app', 'AutoUpdate.swift'])
        self.assertTrue(plistlib.loads((ROOT / 'eul/Info.plist').read_bytes())['LSUIElement'])

    def test_login_is_opt_in_and_updater_is_absent(self):
        app = source('AppDelegate.swift')
        self.assertIn('SMAppService.mainApp', app)
        self.assertIn('--enable-login', app)
        self.assertNotIn('URLSession', source('Store/PreferenceStore.swift'))
        self.assertNotIn('checkUpdate', app)
        self.assertIn('SMAppService', source('Views/Preference/PreferenceGeneralView.swift'))

    def test_no_widget_writes_or_shell_network_polling(self):
        for store in ['Battery','Cpu','Memory','Network','Preference']:
            self.assertNotIn('WidgetCenter', source(f'Store/{store}Store.swift'))
            self.assertNotIn('Container.set', source(f'Store/{store}Store.swift'))
        info = source('Utilities/Info.swift')
        for cli in ['networksetup ', 'ifconfig', 'netstat ']:
            self.assertNotIn(cli,info)

    def test_battery_observes_refresh_even_if_first_read_fails(self):
        store = ' '.join(source('Store/BatteryStore.swift').split())
        self.assertIn('init() { initObserver(for: .StoreShouldRefresh) refresh()', store)

    def test_quiet_when_idle(self):
        prefs = source('Store/PreferenceStore.swift')
        for value in ['smcRefreshRate = 5', 'networkRefreshRate = 5', 'showCPUTopActivities = false']:
            self.assertIn(value, prefs)
        delegate = source('AppDelegate.swift')
        self.assertIn('screensDidSleepNotification', delegate)
        self.assertNotIn('asyncAfter',delegate)
        self.assertIn('invalidate()',delegate)
        self.assertNotIn('system_profiler',source('Utilities/GPU.swift'))
        self.assertIn('menuOpened', source('Store/GpuStore.swift'))
        self.assertNotIn('SMCKit.allKnownTemperatureSensors()',source('Utilities/SmcControl.swift'))

    def test_silicon_temperature_sampling(self):
        control = source('Utilities/SmcControl.swift')
        self.assertIn('DataTypes.FLT',control)
        self.assertIn('isFinite',control)
        self.assertIn('Tp01',control)
        self.assertNotIn('SMCKit.writeData',control)
        self.assertIn('!speeds.isEmpty',source('Views/StatusBar/FanView.swift'))

    def test_can_register_initial_not_found_state(self):
        app = source('AppDelegate.swift')
        self.assertIn('.notFound', app)
        self.assertIn('.notRegistered', app)

    def test_public_distribution(self):
        config = (ROOT / 'eul.xcodeproj/project.pbxproj').read_text()
        self.assertEqual(config.count('PRODUCT_BUNDLE_IDENTIFIER = io.github.hvntonight.eul;'), 2)
        self.assertIn('hvntonight/eul-apple-silicon', source('Store/PreferenceStore.swift'))
        build = (ROOT / 'Local/build.sh').read_text()
        self.assertIn('EUL_BUILD_DIR', build)
        self.assertNotIn('/Volumes/', build)
        self.assertNotIn('PROXY=', build)

if __name__ == '__main__':
    unittest.main(verbosity=2)