# Third-Party Notices

Juice is a modified GPL-3.0 work based on:

- Stasis, commit `e521505c0e7cdd98ca11ed1dc45b0d1db8682ab2`
  - Copyright belongs to the Stasis contributors.
  - License: GNU General Public License version 3.
  - Source: <https://github.com/srimanachanta/Stasis>
- SMCKit
  - Copyright belongs to the SMCKit contributors.
  - License: MIT.
  - Source: <https://github.com/srimanachanta/SMCKit>
- Defaults 9.0.6
  - Copyright belongs to Sindre Sorhus and contributors.
  - License: MIT.
  - Source: <https://github.com/sindresorhus/Defaults>
- Battery Time menu-bar glyph (`Juice/BatteryGlyph.swift`)
  - Copyright (c) 2026 Nicholas Smith.
  - License: Mozilla Public License 2.0 (full text in `LICENSE-MPL-2.0`).
  - Source: <https://github.com/nicholaspsmith/battery-time-menubar>
  - Local changes: the percentage text uses the full menu-bar font size
    (13pt) instead of the upstream minus-2pt size; Juice does not pass the
    trailing time text. The MPL header above the source is retained.

The firmware register identifiers and byte-level charging protocol were checked
against public research in charlie0129/batt (commit
`ee86539e977049d9f15d2641f4545c17eabf679f`, `pkg/smc/charging.go`) and read-only
probes on a MacBook. No batt source is bundled or linked; the Swift register
adapter, transactional rollback, and integration are independently implemented.
Protocol reference: <https://github.com/charlie0129/batt>.
