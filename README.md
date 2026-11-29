# h11_VsettLisp_M0D

Extended VESC LispBM script (`Vsett_lisp_M0D.lisp`) for Dual-VESC e-scooters using a **Hitway h10/h11 or Ausom DT2/DT2pro** display.

Based on the original [aka13-404/VSETT-LISP](https://github.com/aka13-404/VSETT-LISP) project, preserving the classic gear-combo S-mode unlock while adding safety watchdogs, Park mode locking, live front/rear power splitting, traction control, display indicators, and cleaner UART/CAN handling.

## Installation

> [!IMPORTANT]
> **Requirement:** **VESC Firmware v7** (7.x) is required — several LispBM functions/commands used in this script are not supported on older VESC firmware versions.

For hardware wiring, VESC Tool configuration (UART, CAN IDs, ADC setup), and uploading the LispBM script, follow the **[Original Installation Guide (`Installation.md`)](https://github.com/aka13-404/VSETT-LISP/blob/master/Installation.md)** and upload `Vsett_lisp_M0D.lisp` from this repository instead of the original script.

> [!NOTE]
> **Hitway H10/H11 ABE Display Firmware:** Stock ABE display firmware cannot display speeds above **22 km/h** and restricts P-settings. To unlock full speed readout (`0–99+ km/h`) and P-settings (`P11`, `P12`, `P17`, etc.), update the display firmware directly via VESC Tool using **[h11_ABE_Display_Updater](https://github.com/up2smoke/h11_ABE_Display_Updater)**.

---

## Differences Compared to the Original Script

| Area | Original (`VSETT-LISP`) | `Vsett_lisp_M0D.lisp` |
|---|---|---|
| **S-Mode Unlock** | Gear sequence `1-2-3-2-3-2-3` + light ON | Same `gear-key` (`[1 2 3 2 3 2 3]`) + turning light ON via the display light button (`Byte 9 Bit 3`); gear history resets on unlock/exit/watchdog |
| **S-Mode Profiles & Exit** | `profile_S2` & `profile_S3` only; switching to Gear 1 exits S-mode | Adds `profile_S1` (S-mode works in Gears 1–3); exits S-mode by holding **Throttle + Brake (`ADC1 + ADC2`)** for `adc-hold-exit-time` (`0.25 s`) |
| **Park Mode (`P`)** | Not handled | Gear `0` (`P`) locks both Master and Slave motors (`l-current-max = 0.0 A`) |
| **Display Watchdog** | None | Forces S-mode OFF and falls back to locked `profile_3` (or stays at `0.0 A` if parked) if no valid display packet arrives (`> 4.0 s` at boot or `> 1.5 s` in operation) |
| **Dual-Motor Split** | Fixed profile current on both motors | Live **Rear (`P12`)** and **Front (`P11`)** current scaling (`0–100 %`) via display P-settings, applied immediately even without a gear change |
| **Traction Control** | Not supported | Live `adc-tc` toggle (`ON`/`OFF`) via display `P17` (`Byte 6 Bit 2`) |
| **P06 / P07 & Speed** | Static `p06`/`p07`; negative speed can underflow `uint16` | Dynamically updates `p06` (wheel size) & `p07` (magnets) from display frames; clamps speed `>= 0` |
| **Display Indicators** | `(!)` icon set once on S-mode unlock | Real-time `(!)` brake icon (`ADC2`), Cruise icon for S-mode, Light icon, Dual-Motor icon, `E07` motor overtemp & `E09` FET overtemp |
| **UART Framing** | Fixed 2-byte header read (can lose sync on consecutive `0x01`) | Sliding-window `0x01 0x03` header sync with CRC-error yield (resilient against repeated `0x01` and line noise) |
| **Sounds** | None | Optional Kim Possible `boot_sound` and S-mode `unlock_sound` via `foc-beep` |

### Optional ESP32 / ABE Control CAN Integration

The script already includes optional CAN telemetry and sync handlers (`0x0A0001`–`0x0A0005` for light status, AmbiLight, turn-signal icons, bidirectional light sync, and speed telemetry). By default `send_speed_can` is `0` (`OFF`) so the script runs fully standalone. *(Further documentation for the CAN integration will be added later.)*

---

## User Settings Reference

All user-configurable settings are at the top of `Vsett_lisp_M0D.lisp` (lines 1–75).

### 1. Riding Profiles

Each profile is `(list <max-speed km/h> <motor-current A>)`:

```lisp
(define profile_1  (list 15 50))
(define profile_2  (list 19 70))
(define profile_3  (list 21 85))
(define profile_S1 (list 25 70))
(define profile_S2 (list 50 85))
(define profile_S3 (list 150 100))
```

| Variable | Mode / Gear | Default Speed | Default Base Current |
|---|---|---:|---:|
| `profile_1` | Normal — Gear 1 | 15 km/h | 50 A |
| `profile_2` | Normal — Gear 2 | 19 km/h | 70 A |
| `profile_3` | Normal — Gear 3 (also watchdog fallback) | 21 km/h | 85 A |
| `profile_S1` | S-Mode — Gear 1 | 25 km/h | 70 A |
| `profile_S2` | S-Mode — Gear 2 | 50 km/h | 85 A |
| `profile_S3` | S-Mode — Gear 3 | 150 km/h | 100 A |

### 2. CAN Slave VESC

```lisp
(define can_slave_id_list (list 61))
```

List of CAN IDs of the slave VESC(s) (front motor). Must match the CAN ID configured in VESC Tool (multiple IDs are supported, e.g. `(list 61 62)`).

### 3. Live Dual-Motor Power Split (`P11` / `P12`)

Current is scaled dynamically from the active profile's base current using the display P-settings:

- **`P12` → Rear Motor (Master / local `l-current-max`)** *(Display `1–5`, raw `0–4`)*:
  - `P12 = 1`: `0 %` · `P12 = 2`: `25 %` · `P12 = 3`: `50 %` · `P12 = 4`: `75 %` · `P12 = 5`: `100 %`
- **`P11` → Front Motor (Slave via CAN `l-current-max`)** *(Display `0–5`, raw `0–5`)*:
  - `P11 = 0`: `100 %` (disabled / no limit) · `P11 = 1`: `0 %` (Front off) · `P11 = 2`: `25 %` · `P11 = 3`: `50 %` · `P11 = 4`: `75 %` · `P11 = 5`: `100 %`

The **Dual-Motor** display icon turns on automatically when both front (`P11 != 1`) and rear (`P12 > 1`) are enabled.

### 4. Wheel & Motor Parameters (`p06` / `p07`)

```lisp
(define p06 10)
(define p07 30)
```

| Variable | Default | Description |
|---|---:|---|
| `p06` | `10` | Wheel diameter in inches (initial value; dynamically updated from display `P06` if `> 0`) |
| `p07` | `30` | Magnet / pole count (initial value; dynamically updated from display `P07` if `> 0`) |

### 5. S-Mode & ADC Settings

```lisp
(define gear-key [1 2 3 2 3 2 3])
(define adc-threshold 1.2)
(define adc-hold-exit-time 0.25)
(define adc2-active-low 1)
```

| Variable | Default | Description |
|---|---:|---|
| `gear-key` | `[1 2 3 2 3 2 3]` | Gear transition sequence required before switching the light ON via the display button to unlock S-mode |
| `adc-threshold` | `1.2` | Voltage threshold (V) for `ADC1` (throttle `> 1.2 V`) and `ADC2` (brake) detection |
| `adc-hold-exit-time` | `0.25` | Seconds to hold `ADC1 + ADC2` simultaneously to exit S-mode |
| `adc2-active-low` | `1` | `1` = active-low brake input (`< adc-threshold` = pressed); `0` = active-high (`> adc-threshold` = pressed) |

### 6. Temperature Warning Thresholds

```lisp
(define fet-temp-limit 85.0)
(define motor-temp-limit 130.0)
```

| Variable | Default | Display Icon |
|---|---:|---|
| `fet-temp-limit` | `85.0` °C | `E09` (MOSFET over-temperature) |
| `motor-temp-limit` | `130.0` °C | `E07` (Motor over-temperature) |

### 7. Sound, CAN Telemetry & Debug

```lisp
(define boot_sound 0)
(define unlock_sound 0)
(define send_speed_can 0)
(define debug 0)
```

| Variable | Default | Description |
|---|---:|---|
| `boot_sound` | `0` | `1` = Play Kim Possible startup melody via `foc-beep` · `0` = Silent |
| `unlock_sound` | `0` | `1` = Play confirmation beep when S-mode activates · `0` = Silent |
| `send_speed_can` | `0` | `1` = Broadcast speed & gear/S-mode over CAN (`0x0A0005`) · `0` = Off |
| `debug` | `0` | `1` = Print display packet changes to the VESC Lisp console (located in the Debug section below User Settings) · `0` = Off |

---

## Safety Disclaimer

Using custom motor currents, speed limits, and unlocked riding modes carries inherent hardware and riding risks. Always verify your motor, battery, and controller current limits before riding, double-check `can_slave_id_list`, and comply with local laws and road regulations. Use at your own risk.

---

## Credits

- Original script & foundation: **[aka13-404/VSETT-LISP](https://github.com/aka13-404/VSETT-LISP)**
- Original installation guide: **[Installation.md](https://github.com/aka13-404/VSETT-LISP/blob/master/Installation.md)**
