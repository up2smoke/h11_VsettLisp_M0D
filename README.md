# h11_VsettLisp_M0D

Extended VESC LispBM riding script (`Vsett_lisp_M0D.lisp`) for Dual-VESC e-scooters using a **Hitway H11 / H10** or **Ausom DT2 / DT2 Pro** display.

Built on [aka13-404/VSETT-LISP](https://github.com/aka13-404/VSETT-LISP), it keeps the classic gear-combo **Police Mode** (protecting S-mode unlock) while adding instant Throttle+Brake exit, safety watchdogs, Park mode motor locking, live front/rear power splitting, traction control, real-time display indicators, and rock-solid UART/CAN handling.

---

## Differences Compared to the Original Script

| Area | Original (`VSETT-LISP`) | `Vsett_lisp_M0D.lisp` |
|---|---|---|
| **Police Mode (S-Mode Protection)** | Gear sequence `1-2-3-2-3-2-3` + light ON | Protects S-mode: boots locked, same `gear-key` + display light unlock; gear history resets on unlock/exit/watchdog |
| **S-Mode Profiles & Instant Exit** | `profile_S2` & `profile_S3`; Gear 1 exits | Adds `profile_S1` (Gears 1–3); instant Police-Mode exit via **Throttle + Brake** hold (`0.25 s`) |
| **Park Mode (`P`)** | Not handled | Gear `0` (`P`) locks both Master and Slave motors (`0.0 A`) |
| **Display Watchdog** | None | Police-Mode fallback: forces S-mode OFF and reverts to locked `profile_3` on display packet loss |
| **Dual-Motor Split** | Fixed current on both motors | Live **Rear (`P12`)** and **Front (`P11`)** current scaling (`0–100 %`) via display |
| **Traction Control** | Not supported | Live `adc-tc` toggle (`ON`/`OFF`) via display `P17` |
| **P06 / P07 & Speed** | Static `p06`/`p07`; negative speed underflow | Dynamic `p06` / `p07` sync from display; speed clamped `>= 0` |
| **Display Indicators** | `(!)` icon set once on unlock | Live brake `(!)`, Cruise (S-mode), Light, Dual-Motor, `E07` motor & `E09` FET temp |
| **UART Framing** | Fixed 2-byte header read | Sliding-window `0x01 0x03` header sync resilient against line noise |
| **Sounds** | None | Optional startup & S-mode unlock beeps via `foc-beep` |

---

## Quick Start

> [!IMPORTANT]
> **Requirement:** **VESC Firmware v7** (7.x) is required — older VESC firmware versions do not support all LispBM functions used in this script.

1. Follow the **[Original Installation Guide (`Installation.md`)](https://github.com/aka13-404/VSETT-LISP/blob/master/Installation.md)** for wiring, UART, CAN IDs, and ADC setup.
2. Upload **`Vsett_lisp_M0D.lisp`** from this repository instead of the original script.
3. Adjust your riding profiles and `can_slave_id_list` at the top of the script (see [REFERENCE.md](REFERENCE.md)).

> [!NOTE]
> **Stock ABE Display?** Original Hitway H10/H11 ABE display firmware caps speed at **22 km/h** and locks P-settings. Flash **[h11_ABE_Display_Updater](https://github.com/up2smoke/h11_ABE_Display_Updater)** via VESC Tool to unlock `0–199+ km/h`, `P11`/`P12`/`P17`, and Park mode.

---

## Technical Reference

For all configurable parameters, default tables, `P11`/`P12` scaling examples, ADC thresholds, temperature limits, UART protocol details, and optional ESP32/CAN telemetry IDs, see:

- **[Technical Reference (`REFERENCE.md`)](REFERENCE.md)** — Complete User Settings, Protocol & CAN Integration Reference

---

## Companion Projects

- **[up2smoke/h11_ABE_Display_Updater](https://github.com/up2smoke/h11_ABE_Display_Updater)** — VESC Tool package & custom `h11Display_vesc.bin` firmware unlocking full speed readout (`0–199+ km/h`), 15 P-settings (`P11`/`P12`/`P17`), Park mode, and smart status icons.
- **[up2smoke/ABE_Control](https://github.com/up2smoke/ABE_Control)** — Optional ESP32-S3 companion controller for lighting, turn signals, brake light, WLED ambient LEDs, and BLE-to-CAN Smart-BMS bridge.

---

## Safety Disclaimer

Using custom motor currents, speed limits, and unlocked riding modes carries inherent hardware and riding risks. Always verify your motor, battery, and controller current limits before riding, double-check `can_slave_id_list`, and comply with local laws and road regulations. Use at your own risk.

---

## Credits

- Original script & foundation: **[aka13-404/VSETT-LISP](https://github.com/aka13-404/VSETT-LISP)**
- Original installation guide: **[Installation.md](https://github.com/aka13-404/VSETT-LISP/blob/master/Installation.md)**
