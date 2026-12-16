# Windows setup compatibility

Glaze-R installs under %LOCALAPPDATA%\Programs\com.glazer by default.
Stable and nightly have separate program folders, uninstall entries,
WebView2 profiles and roaming data folders (Glaze-R and Glaze-R-nightly).
Setup refuses a folder containing Glaze.exe, even alongside Glaze-R.exe.
Keep the internal GlazeSetup.exe filename in the uninstall subfolder.
The in-app updater uses it to recognize an installed copy.

## Preferences

Both channels historically use the Windows roaming known folder followed by
com.glazer\Glaze-R\shared_preferences.json, derived from CompanyName and
ProductName. Portable builds also use this location. Uninstall keeps these
preferences even if the user elects to delete a channel's data. Do not assume
an absent database means no other installation needs the preferences.

Use separate Windows users to isolate channels today. Redirecting APPDATA alone
does not change the known folder. Before separating preferences in a future
release, classify device-wide and channel-specific keys, retain the stable path,
and migrate only reviewed settings once into an empty nightly store. Do not
copy credentials or sync state or delete the shared source.

## Verification

From windows/installer/app, copy assets/fonts/InterVariable.ttf from the
repository into the same relative path under the setup app. Run flutter pub get,
flutter analyze and flutter test test/setup_test.dart. These tests use temporary
directories and a fake Windows system. Test actual installation, update and
removal only inside a disposable Windows environment.
