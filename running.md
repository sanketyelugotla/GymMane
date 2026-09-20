<div align="center">

# Running GymMane

</div>

---

## Prerequisites

```bash
flutter pub get
```

Requires Flutter 3.41+ (Dart 3.11+), the Android SDK/platform-tools, and `adb`
on your `PATH` (normally at `$ANDROID_HOME/platform-tools/adb` or
`~/Library/Android/sdk/platform-tools/adb` on macOS).

## 1. Android emulator

List the emulators Android Studio/AVD Manager has configured:

```bash
flutter emulators
```

Launch one:

```bash
flutter emulators --launch <emulator-id>   # e.g. Pixel_8
```

No emulator yet? Create one:

```bash
flutter emulators --create --name pixel8
```

Once it boots, confirm it shows up as a device, then run the app on it:

```bash
flutter devices
flutter run -d <device-id>                 # e.g. emulator-5554
```

While `flutter run` is attached: `r` hot reload, `R` hot restart, `q` quit,
`d` detach (leaves the app running on the device).

## 2. Physical Android device

### USB debugging

1. On the phone: **Settings → About phone**, tap **Build number** 7 times to
   unlock Developer options.
2. **Settings → Developer options**, enable **USB debugging**.
3. Connect the phone via USB.
4. Accept the **Allow USB debugging?** prompt on the phone (tick "always
   allow from this computer" to skip it next time).
5. Verify the connection, then run:

```bash
adb devices          # should list the phone as "device", not "unauthorized"
flutter devices
flutter run -d <device-id>
```

### Wireless debugging

**Option A — Android 11+ (no cable needed at all):**

1. **Settings → Developer options → Wireless debugging**, enable it.
2. Tap **Pair device with pairing code** — it shows an IP:port and a 6-digit
   code.
3. On your computer:

```bash
adb pair <ip>:<pairing-port>     # enter the 6-digit code when prompted
```

4. Back on the phone's **Wireless debugging** screen, note the main
   connection IP:port (different from the pairing port), then:

```bash
adb connect <ip>:<connect-port>
flutter devices
flutter run -d <device-id>
```

**Option B — start over USB, then go wireless (works on older Android too):**

1. Connect via USB, enable USB debugging, and authorize the computer (see
   above).
2. Switch the device to listen over Wi-Fi:

```bash
adb tcpip 5555
```

3. Unplug the USB cable.
4. Find the phone's IP address (**Settings → About phone → Status**, or
   `adb shell ip addr show wlan0`).
5. Connect to it:

```bash
adb connect <device-ip>:5555
flutter devices
flutter run -d <device-id>
```

Both the phone and the computer must be on the same Wi-Fi network. To go
back to USB, run `adb usb`.

## 3. Building an APK

Standard release build:

```bash
flutter build apk
# build/app/outputs/flutter-apk/app-release.apk
```

### Split per ABI

Produces one smaller APK per CPU architecture instead of one universal APK:

```bash
flutter build apk --split-per-abi
```

Output:

```
build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk
build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
build/app/outputs/flutter-apk/app-x86_64-release.apk
```

### Installing a split APK with adb

Check the connected device's ABI so you install the matching APK:

```bash
adb shell getprop ro.product.cpu.abi     # e.g. arm64-v8a
```

Install it (`-r` reinstalls/updates an existing install):

```bash
adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

With more than one device/emulator attached, target one explicitly:

```bash
adb devices                               # list serials
adb -s <serial> install -r build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

## Known issues in this environment

- The Gradle wrapper (`android/gradle/wrapper/gradle-wrapper.properties`)
  downloads Gradle from `services.gradle.org`, which redirects to a GitHub
  release asset. On slow/sandboxed networks this download can time out
  before completing — if `flutter run`/`flutter build` fails with a
  `ConnectException: Operation timed out` inside `GradleWrapperMain`, just
  retry, or pre-download the zip and point `distributionUrl` at a local
  `file://` path for one build. Once Gradle 8.14 is cached under
  `~/.gradle/wrapper/dists/gradle-8.14-all/`, this doesn't recur.
- `android/settings.gradle.kts` pins the Android Gradle Plugin and Kotlin
  plugin versions (currently AGP 8.11.1, Kotlin 2.2.20) to the minimum
  versions this Flutter SDK requires. As Flutter releases move forward
  these floors will rise again — if you see *"Your project's Android
  Gradle Plugin/Kotlin version is lower than Flutter's minimum supported
  version"*, bump the matching version in `settings.gradle.kts`, or bypass
  the check for a single run/build:

```bash
flutter run --android-skip-build-dependency-validation
flutter build apk --android-skip-build-dependency-validation
```
