<p align="center">
  <img src="assets/branding/nexusflow_icon.png" alt="NexusFlow logo" width="96">
</p>

<h1 align="center">NexusFlow Mobile</h1>

<p align="center">
  The Android operational companion for configuring, monitoring, and controlling NexusFlow IoT workflows.
</p>

NexusFlow Mobile is a Flutter client for field operations around a modular IoT platform. It shares a backend, MQTT broker, flows, devices, and alert model with the NexusFlow web dashboard, while focusing on work that benefits from a phone: live monitoring, quick actuator control, ESP32 onboarding, push alerts, and incident acknowledgment.

The web dashboard remains the main authoring and administration surface. The mobile app provides a read-only flow blueprint, live module workspace, device management, and portable response tools.

> **Platform status:** Android is the only supported runtime target. This repository intentionally contains only the Android runner; no other platform runners are included.

## System overview

![NexusFlow system and client responsibility overview](.github/readme-assets/system-overview.png)

## Mobile experience

| Home overview | Live sensor modules | Android push alerts |
|:---:|:---:|:---:|
| <img src=".github/readme-assets/home-overview.png" alt="NexusFlow mobile home overview" width="230"> | <img src=".github/readme-assets/live-sensor-modules.png" alt="Live soil, rain, and gas sensor modules" width="230"> | <img src=".github/readme-assets/android-push-alerts.png" alt="NexusFlow alerts in the Android notification tray" width="230"> |

| Read-only flow blueprint | ESP32 SoftAP onboarding |
|:---:|:---:|
| <img src=".github/readme-assets/flow-blueprint-tablet.png" alt="Read-only NexusFlow blueprint" width="520"> | <img src=".github/readme-assets/device-provisioning-start.png" alt="ESP32 SoftAP provisioning start" width="230"> |

## Capabilities

- Authenticated account lifecycle with registration, email verification, password recovery, secure session restoration, refresh, and terminal logout cleanup.
- Live MQTT telemetry, connection health, reconnect handling, sensor charts, and actuator commands.
- Flow catalog, mobile module workspace, alert preferences, and a read-only node-and-edge blueprint.
- Device status and metrics, flow linking, Wi-Fi reset, manual registration, and Android ESP32 SoftAP provisioning.
- Firebase Cloud Messaging, Android notification channels, notification history, missed-alert recovery, deep links, and incident acknowledgment.
- Home health overview, account settings, alert policies for authorized users, and persisted light/dark theme preferences.

## Architecture

The codebase follows feature-oriented clean architecture with shared services at the application boundary.

| Layer | Responsibilities |
|---|---|
| Presentation | Flutter widgets, BLoC/Cubit state, navigation, and interaction listeners |
| Domain | Entities, repository contracts, and use cases expressed as NexusFlow operations |
| Data | Dio REST sources, MQTT sources, repositories, secure/local persistence, and platform adapters |
| Core services | Environment policy, auth/session security, MQTT lifecycle, notifications, routing, updates, logging, and theme |
| Dependency injection | `get_it` registrations and authentication-to-feature session synchronization |

```text
lib/
|-- core/          Shared configuration, network, MQTT, notifications, routes, and services
|-- di/            Dependency registration and account-session synchronization
|-- features/      Feature-specific data, domain, and presentation layers
`-- main.dart      Application bootstrap and root lifecycle listeners

test/              Unit, widget, security-policy, and race-regression coverage
config/            Tracked environment template; real local values remain ignored
android/           Supported platform runner and network-security policy
```

Important implementation choices include:

- BLoC/Cubit for explicit UI state transitions.
- `get_it` for shared service and feature dependency lifetimes.
- `go_router` for public, authenticated, nested, and notification-driven navigation.
- Dio for REST, bearer authentication, secure cookies, CSRF handling, and coordinated token refresh.
- `mqtt_client` for TLS-backed telemetry and control streams.
- Flutter secure storage for tokens, cookies, device identity, and the canonical session origin.
- Hive for account-scoped notification queues and inbox state; SharedPreferences for UI preferences.
- Firebase Messaging and local notifications for Android alert delivery and interaction.

## Security model

- The backend origin is a compile-time setting. No production API URL is hardcoded or used as a fallback.
- Normal builds require an absolute HTTPS origin. Local HTTP and plaintext MQTT are limited to explicitly enabled debug builds and private/local hosts.
- Authenticated requests are restricted to the origin bound to the current session. Public auth endpoints use isolated clients and do not receive the authenticated cookie jar.
- Access tokens, refresh cookies, and the session origin are stored through platform secure storage. Cookie expiry is enforced.
- CSRF bootstrap and concurrent 401 refresh are single-flight, cancelable, and session-checked. Requests are replayed at most once.
- Authentication, flows, settings, MQTT, push registration, and notification persistence are generation-scoped so late work from account A cannot mutate account B.
- MQTT uses TLS and normal platform certificate validation by default. Credentials and topic ownership are cleared at account boundaries.
- Debug logging is sanitized, and sensitive call sites avoid emitting credentials, payloads, topics, identifiers, email addresses, or provisioning data.

An API address is client configuration, not a secret: it can still be recovered from a compiled app. Backend authentication, authorization, rate limiting, and infrastructure security remain mandatory.

## Requirements

- Flutter 3.35.6 or newer on the stable channel.
- Dart 3.9.2 or a compatible version supplied by Flutter.
- Java 17 and an Android SDK/toolchain accepted by `flutter doctor`.
- An Android device or emulator.
- A compatible NexusFlow backend. Live MQTT features require server-issued per-user broker credentials.
- Firebase configuration and backend push registration for FCM features.
- A physical Android phone and compatible ESP32 firmware for SoftAP provisioning.

## Configuration

Create the ignored local environment file from the tracked template.

Windows PowerShell:

```powershell
Copy-Item config/environment.example.json config/environment.json
```

macOS/Linux shell:

```bash
cp config/environment.example.json config/environment.json
```

Edit `config/environment.json` locally:

```json
{
  "API_BASE_URL": "https://your-backend.example",
  "ALLOW_INSECURE_LOCAL_MODE": "false"
}
```

- Use an HTTPS origin without an application path, query, fragment, or embedded credentials.
- Keep `ALLOW_INSECURE_LOCAL_MODE` set to `false` for normal development and production-like builds.
- Never commit `config/environment.json`; it is intentionally ignored.
- Dart defines are compile-time values. Stop and rerun the app after changing the file.

## Install and run

```powershell
flutter pub get --enforce-lockfile
flutter run --dart-define-from-file=config/environment.json
```

### VS Code

The shared launch configuration supplies the environment file automatically:

1. Select an Android phone or emulator.
2. Select `NexusFlow (debug)` in **Run and Debug**.
3. Press `Ctrl+F5` or choose **Run > Run Without Debugging**.

Profile and release launch configurations are also available for targeted checks. Release distribution still requires private signing material that is deliberately absent from the repository.

### Explicit local transport mode

Local HTTP or plaintext MQTT is intended only for trusted development networks. It requires a debug build, `ALLOW_INSECURE_LOCAL_MODE=true`, and a loopback/private/link-local/`.local` destination. Release/profile Android policy denies cleartext globally except for the fixed ESP32 provisioning address.

## Verification

The CI workflow uses pinned actions, read-only repository permissions, Java 17, Flutter 3.35.6, lockfile-enforced dependency resolution, formatting, analysis, tests, and Android debug/profile builds.

Run the main checks locally:

```powershell
flutter pub get --enforce-lockfile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test --dart-define-from-file=config/environment.example.json
flutter build apk --debug --dart-define-from-file=config/environment.example.json
flutter build apk --profile --dart-define-from-file=config/environment.example.json
```

The debug-local transport policy has a separate opt-in test:

```powershell
flutter test test/core/services/mqtt_insecure_local_mode_test.dart --dart-define=API_BASE_URL=https://api.example.com --dart-define=ALLOW_INSECURE_LOCAL_MODE=true
```

## Runtime boundaries

Automated checks and emulator startup do not prove every external workflow end to end:

- Login, profile data, refresh, and account operations require a reachable compatible backend and a valid account.
- MQTT needs server-issued credentials, broker authorization, and a certificate chain trusted by Android.
- Push behavior requires Firebase delivery and correct backend device ownership/deregistration.
- ESP32 provisioning requires a physical Android phone, the `ESP32_Setup` access point, and a unique device password supplied by the firmware.
- The current firmware endpoint at `192.168.4.1` uses HTTP. Android narrows the cleartext exception to that address, but full provisioning confidentiality requires firmware HTTPS or authenticated application-layer encryption.
- Notification Hive boxes are account-scoped but are not encrypted at rest.
- Data-only background messages are reconciled through authenticated history sync after resume rather than being written to Hive from the Firebase background isolate.

## Release status

- Automated Play Store and Shorebird deployment is intentionally disabled pending a separately reviewed release workflow.
- Android signing keys and `key.properties` are private local files and are not part of the repository.
- Non-Android releases are outside the project scope; no other platform runners are included.

## License

No license file has been selected yet.
