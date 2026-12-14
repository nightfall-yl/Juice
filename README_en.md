# Juice

Juice is an independent, open-source macOS menu bar app for Apple Silicon
MacBooks. It monitors battery and power data and can manage low-level charging
controls through an explicitly approved privileged helper.

Version 6.0.1 adds secure background updates from the official GitHub Releases
page. Juice checks stable releases after launch and every six hours, verifies
the GitHub SHA-256 digest, app signature, bundle identity, version, and arm64
architecture, then replaces the installed app through a rollback-capable helper.

This project does not contain AlDente Pro code, assets, activation logic, or
modified binaries. It implements similar battery-care workflows from public
behavior descriptions and GPL-compatible open-source foundations.

## Version 6.1.5 (Build 26)

Outline of everything shipped since 6.1 (exclusive); intermediate rework is
not listed:

**Materials and appearance**

- Materials converge to a single rendering entry, following system appearance
  and Reduce Transparency; in-app material overrides were removed.
- Dashboard cards reveal the window's L0 glass; colored foregrounds use
  deepened inks in light mode for readability.

**Dashboard**

- Replaced `NSPopover` with a borderless `NSPanel`; outside clicks close it
  reliably.
- Long-press editing: hide cards, drag to reorder, with a dock for closed
  cards.
- Menu-bar battery icon redrawn in the macOS 15 monochrome template style;
  fixed inactive display dimming on multi-screen setups.

**Settings**

- Restructured into a System Settings–style split window: glassy sidebar,
  solid detail pane, no titlebar.
- "Permission Management" became "Sleep Management"; the control service is
  auto-detected at launch with one-click re-authorization.
- Pinned plain-text header doubles as a drag handle, with back / forward
  buttons backed by a history stack.
- Dedicated light-mode palette; interface copy completed in Chinese and
  English.

**Engineering**

- App icon rebuilt on the macOS template; fixed the `@Observable` macro build
  failure with Swift 6.2.4 and the macOS 15.x SDK.

The charging-policy core is unchanged. See the
[6.1.5 release notes](BuildSupport/release-notes-6.1.5.md).

## Version 6.1 (Build 21)

The menu-bar battery is horizontal with left-to-right fill. Dark digits and
charging marks retain one
color across the state-colored charge and pale gray-blue empty track. The item
uses 20 points without digits and 26 points with digits inside, including one
point of padding on each side. Combined power readouts still fit their wattage
text. Light/dark rendering includes empty, half-full and full batteries, low
power mode, disabled state colors, and three-digit wattages.

- Firmware holds use the unrounded hardware capacity and round up once when
  writing the whole-percent boundary. This fixes fractional capacity above the
  old rounded-down boundary switching an attached MacBook to battery power.
  Holding above a newly lowered target does not deliberately discharge toward
  that target. Normal charging still stops at the configured limit.
- Both held endpoints remain fixed across polling and charge-limit edits until
  charging resumes or power is disconnected. Awake and sleep holds are stored
  separately so a temporary sleep boundary cannot replace the awake interval.
- Paused charging is verified with three fresh power samples and rechecked
  every eight seconds. Sustained charging or discharging reports a control
  failure; an accepted register write alone no longer confirms a successful hold.
- Firmware interval diagnostics include raw capacity, applied endpoints,
  activation and sleep state. Explicit discharge remains a separate user action.

Short observations on the affected machine showed zero battery power while
the adapter supplied the system, including limit changes and sleep/wake
transitions. Sustained sleep, full charge cycles and other firmware remain
unverified. See [6.1 release notes](BuildSupport/release-notes-6.1.md).

## Requirements

- Apple Silicon MacBook
- macOS 14 or later
- Administrator approval for charge-control features

Monitoring works without the privileged helper. Unsupported controls are
disabled rather than forced.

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
- MagSafe LED states when supported
- Pause charging while sleeping
- Optional charging-state preservation after the app quits
- Prevent sleep until the charge limit is reached
- Scheduled charge limits, Top Up, calibration, pause, and discharge tasks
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

Users upgrading from 6.0 must install 6.0.1 manually once because 6.0 did not
yet contain the updater. Updates after 6.0.1 can be completed inside Juice.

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

Juice is licensed under GPL-3.0 because it is based on the GPL-3.0 Stasis
project. See `LICENSE` and `THIRD_PARTY_NOTICES.md`.

