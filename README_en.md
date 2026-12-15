# Juice

Juice is an independent, open-source macOS menu bar app for Apple Silicon
MacBooks. It monitors battery and power data and can manage low-level charging
controls through an explicitly approved privileged helper.

Juice supports secure background updates from the official GitHub Releases
page. It checks stable releases after launch and every six hours, verifies the
GitHub SHA-256 digest, app signature, bundle identity, version, and arm64
architecture, then replaces the installed app through a rollback-capable helper.

## Version 1.0.0 (Build 1)

Juice is forked from [Aidente](https://github.com/buffoons8-sketch/Aidente) and
incorporates the BatteryGlyph menu-bar battery rendering from
[battery-time-menubar](https://github.com/nicholaspsmith/battery-time-menubar);
its foundation is the GPL-3.0 project
[Stasis](https://github.com/srimanachanta/Stasis), with
[SMCKit](https://github.com/srimanachanta/SMCKit) and
[Defaults](https://github.com/sindresorhus/Defaults). Building on these, Juice
delivers a major UI overhaul for Apple Silicon, adds peripheral / Bluetooth
hardware battery monitoring and a new menu-bar charging icon, and resets its
version to 1.0.0.

**Brand and version**

- Fully renamed to Juice: display name, bundle id, Swift module and type
  prefixes, service labels, signing identity, and repository URL were all
  switched. The GitHub repository is `nightfall-yl/Juice`.
- Version reset to 1.0.0 (Build 1), with the bundle id, service label, and
  signing identity all using fresh Juice identifiers — a clean start as a
  brand-new app.

**Appearance**

- The app icon now uses the Juice character: an 85% three-tone green cell with
  a face and a layered yellow drinking straw.
- The menu-bar battery is drawn directly by BatteryGlyph through a
  drawing-handler `NSImage`, staying crisp on secondary displays. Charging
  drives the Volta straw-sipping animation, which stops when Reduce Motion is
  enabled. Readout style and battery-percentage placement continue to apply.
- Removed the trademark statement from Settings → About → Legal & Open Source;
  the open-source copy now credits the fork sources Aidente and
  battery-time-menubar.

**Dashboard**

- New Accessories card: a horizontal list of connected Bluetooth accessories
  with their remaining battery, merging system Bluetooth, the accessory power
  registry, and BLE sources with event-driven refresh; offline devices are
  hidden entirely.

**Charging control**

- Charging-policy persistence and boot restore: when "Stop charge management on
  app quit" is off, a policy snapshot is written to the root preference domain
  and restored once at boot by a dedicated LaunchDaemon.
- Fixed false "charging control inactive" reports on cold start: disconnect
  policy and health checks are deferred by two seconds and transient
  communication errors are retried once, so a startup connection failure is no
  longer recorded as a persistent failure.
- Added an optional self-signed certificate signing script
  `BuildSupport/setup-signing.sh`. Signing is anchored to bundle id plus
  certificate fingerprint, so Bluetooth and other TCC grants survive upgrades;
  ad-hoc signing remains the fallback when it is not configured.

See the [1.0.0] section of the [changelog](CHANGELOG.md). Historical 0.6.1.x
release notes are under `BuildSupport/release-notes-*.md`.

## Requirements

- Apple Silicon MacBook
- macOS 14 or later
- Administrator approval for charge-control features

Monitoring works without the privileged helper. Unsupported controls are
disabled rather than forced.

## Firmware updates and charge control

On some Apple Silicon Macs, third-party tools can no longer write the low-level
SMC charge-control keys. The cause is **firmware**: starting with firmware
20457.0.125.0.2 (shipped with the macOS 27 developer beta 4), even a helper
running as root receives "not authorized". This is a system-level change
affecting charge limiters in general (AlDente, batt, Battery Toolkit, and
others), not Juice alone.

- On standard macOS 26 (Tahoe) firmware, charge control is unaffected.
- macOS 27 and systems with the same newer firmware may be affected; macOS 26.7
  is also believed likely to be affected, but this has not been verified.

On affected machines you may see:

- A configured charge limit having no effect, with the battery still charging
  to 100%
- Pause, discharge, calibration, and sailing controls failing to take effect
- Juice reporting that charging control is inactive

Juice 1.0.0 does not yet support the firmware path that hands charging to the
native macOS charge limit. If you encounter these issues, use the built-in
Charge Limit in System Settings → Battery (80 / 85 / 90 / 95 / 100%) to cap
charging instead. Juice's battery monitoring, power-flow view, health and
capacity history, and accessory battery readings are unaffected and continue to
work.

If you want to keep trying charge control on newer firmware, take a look at the
upstream project [Aidente](https://github.com/buffoons8-sketch/Aidente). Its 6.2
release adapts to some newer firmware through the native macOS charge limit.
Support still depends on the specific Mac model and firmware version, so this
is not guaranteed to help.

Low-level charge control relies on private interfaces, and future firmware and
system updates may change their behavior further. Whether charge control is
available is best judged by what Juice reports at runtime.

## Features

- Configurable charge limit
- Sailing range to avoid micro-charging
- Automatic or one-time discharge
- Top Up to 100%
- Persistent multi-stage calibration:
  - charge to 100%
  - discharge to the configured low level
  - recharge to 100%
  - hold at full charge
  - restore the saved charge limit
- Heat protection with five-minute hysteresis
- Hardware and macOS battery percentages
- One-decimal battery-health estimate based on full versus design capacity
- Design, current, and estimated full-charge capacity in mAh
- Long-term capacity history from first run onward with one point per day
- 30-day, one-year, and all-time capacity-history chart ranges
- Battery health, cycle count, temperature, voltage, current, and power
- Power-flow visualization
- Live adapter and battery voltage/current readings inside the power-flow nodes
- Compact active charger protocol/voltage/current/wattage display in the charge-limit card
- Direct dashboard toggles for heat protection, sleep pause, and sailing
- Accessories card in the dashboard: lists connected Bluetooth accessories with
  their remaining battery, merging system Bluetooth, the accessory power
  registry, and standard BLE sources with event-driven refresh; offline devices
  are hidden
- MagSafe LED states when supported
- Pause charging while sleeping
- Optional charging-state preservation after the app quits, with the policy
  persisted and restored automatically at boot
- Prevent sleep until the charge limit is reached
- Scheduled charge limits, Top Up, calibration, pause, and discharge tasks
- Menu-bar battery icon drawn by BatteryGlyph, with the Volta straw-sipping
  animation while charging (stops when Reduce Motion is enabled); the battery
  percentage can be hidden or shown next to the icon
- Login launch and customizable menu-bar/dashboard display
- Follow-system language mode plus instant Chinese/English switching
- Optional Liquid Glass appearance that adapts to macOS 26/27 system materials
  and falls back to a compatible translucent effect on older macOS versions
- Unicode-safe live energy app names sourced from macOS application metadata
- Apple Shortcuts-compatible URL actions
- Opt-in issue recording with a copyable support ID
- One-click, locally generated diagnostic ZIP with privacy redaction
- Optional crash-report collection and opt-in energy-app names
- Bundled on-demand CLI with no additional resident process
- Standalone dashboard on app reopen when the menu bar icon is hidden
- Automatic and manual update checks against official stable GitHub Releases
- One-click background download, verification, installation, and relaunch
- Rollback to the previous app when replacement or relaunch fails

## Install

Drag `Juice.app` to `/Applications`, open it, then enable charge management in
Settings → Charging, then authorize the administrator installation. On later
updates or app replacements, Juice prompts for re-authorization at launch when
charge management is on; click Re-authorize Now and use the macOS administrator
dialog.

The distributed local build is ad-hoc signed, not Apple-notarized. If Finder
blocks the first launch, right-click the app and choose Open.

## Shortcuts URLs

Use Shortcuts → Open URLs with one of:

```text
juice://set-limit?value=80
juice://top-up
juice://calibrate
juice://pause
juice://discharge?value=70
juice://resume
```

## Diagnostics and CLI

Open Settings → Diagnostics to start an issue-recording session or export a
diagnostic ZIP. The default package excludes energy-app names and intentionally
does not collect account names, serial numbers, or network configuration.

The optional CLI is bundled at:

```text
/Applications/Juice.app/Contents/Resources/juice
```

It can show status or trigger the same URL-based actions as the graphical app:

```text
juice status
juice limit 80
juice pause
juice resume
juice dashboard
juice diagnostics
```

## Build from source

The repository includes fixed copies of its open-source dependencies so it can
build without downloading packages:

```text
chmod +x BuildSupport/build_app.sh
BuildSupport/build_app.sh
```

The output is `Dist/Juice.app`.

Run `zsh BuildSupport/test_charging.sh` after building for hardware-free charging
policy and ordered-write regression tests. Render the production icon at 3x with
`Dist/Juice.app/Contents/MacOS/Juice --render-status-icons=/tmp/Juice-icons.png`.

## Safety and uninstall

Before uninstalling, turn off Manage Charging in Settings → Charging. This
unregisters the privileged helper and restores the default charge, adapter, and
MagSafe LED states.

Low-level SMC controls are private interfaces and may change in future macOS
versions. Use at your own risk and keep a charger available during calibration.

## License and attribution

Juice is forked from Aidente and based on the GPL-3.0 Stasis project, so it is
licensed under GPL-3.0; the BatteryGlyph menu-bar battery rendering is
incorporated from battery-time-menubar (MPL-2.0). See `LICENSE`,
`LICENSE-MPL-2.0`, and `THIRD_PARTY_NOTICES.md`.

