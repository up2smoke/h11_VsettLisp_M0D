# h11_VsettLisp_M0D — Technical Reference

[← Back to Overview (`README.md`)](README.md)

All user-configurable settings are located at the top of `Vsett_lisp_M0D.lisp` (lines 1–75). Everything below `;Stuff below this line is for nerds...` is internal logic (including `(define debug 0)` in the Debug section).

---

## 1. Riding Profiles

Each profile is defined as `(list <max-speed km/h> <motor-current A>)`:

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

> [!NOTE]
> `max-speed` and `l-current-max` are applied to both the **Master (local)** and all **CAN Slaves**. The profile current serves as the base current scaled dynamically by `P11`/`P12`.

---

## 2. CAN Slave VESC

```lisp
(define can_slave_id_list (list 61))
```

List of CAN IDs of the slave VESC(s) (front motor). Must match the CAN ID configured in VESC Tool (multiple IDs are supported, e.g. `(list 61 62)`).

---

## 3. Live Dual-Motor Power Split (`P11` / `P12`)

Current is scaled dynamically from the active profile's base current using the display P-settings, applied immediately even without a gear change (except in Park mode `P`, which keeps both motors locked at `0.0 A`):

| P-Setting | Motor Target | Display / Frame Bits | Power Scaling |
|---|---|---|---|
| **`P12`** | Rear Motor (Master / local `l-current-max`) | Display `1–5` (`Byte 11 Bits 0–2`, raw `0–4`) | `1`: `0 %` · `2`: `25 %` · `3`: `50 %` · `4`: `75 %` · `5`: `100 %` |
| **`P11`** | Front Motor (Slave via CAN `l-current-max`) | Display `0–5` (`Byte 11 Bits 3–5`, raw `0–5`) | `0`: `100 %` (no limit) · `1`: `0 %` (off) · `2`: `25 %` · `3`: `50 %` · `4`: `75 %` · `5`: `100 %` |

**Example Combinations (Gear 3, 85 A Base):**

| `P12` (Rear) | `P11` (Front) | Rear Current | Front Current | Mode |
|:---:|:---:|---:|---:|---|
| `5` | `5` | 85.0 A | 85.0 A | Dual, full power |
| `5` | `3` | 85.0 A | 42.5 A | Rear-biased |
| `2` | `5` | 21.25 A | 85.0 A | Front-biased |
| `5` | `1` | 85.0 A | 0.0 A | Single Rear |
| `5` | `0` | 85.0 A | 85.0 A | No `P11` limit |

The **Dual-Motor** display icon (`Byte 5 Bit 5`) turns on automatically whenever both front (`P11 != 1`) and rear (`P12 > 1`) are enabled.

---

## 4. Wheel & Motor Parameters (`p06` / `p07`)

```lisp
(define p06 10)
(define p07 30)
```

| Variable | Default | Description |
|---|---:|---|
| `p06` | `10` | Wheel diameter in inches (initial value; dynamically updated from display `P06` if `> 0`) |
| `p07` | `30` | Magnet / pole count (initial value; dynamically updated from display `P07` if `> 0`) |

---

## 5. Police Mode (S-Mode Protection), Watchdog & ADC Settings

- **S-Mode:** Activates the unlocked `profile_S1`–`profile_S3` riding profiles.
- **Police Mode:** Protects S-Mode — the scooter always boots locked in normal profiles (`profile_1`–`profile_3`), requires the hidden unlock sequence to enter S-Mode, supports instant exit via `ADC1 + ADC2` hold, and automatically reverts to locked mode on reboot or display watchdog timeout.

```lisp
(define gear-key [1 2 3 2 3 2 3])
(define adc-threshold 1.2)
(define adc-hold-exit-time 0.25)
(define adc2-active-low 1)
```

| Variable | Default | Description |
|---|---:|---|
| `gear-key` | `[1 2 3 2 3 2 3]` | Gear transition sequence required before switching the light ON via the display button (`Byte 9 Bit 3`) to unlock S-mode |
| `adc-threshold` | `1.2` | Voltage threshold (V) for `ADC1` (throttle `> 1.2 V`) and `ADC2` (brake) detection |
| `adc-hold-exit-time` | `0.25` | Seconds to hold `ADC1 + ADC2` simultaneously to exit S-mode (after releasing once) |
| `adc2-active-low` | `1` | `1` = active-low brake input (`< adc-threshold` = pressed); `0` = active-high (`> adc-threshold` = pressed) |

- **S-Mode Indicator:** Displayed via the **Cruise icon** (`Byte 3 Bit 2`).
- **Display Watchdog (Police-Mode Fallback):** If no valid display packet arrives for `> 4.0 s` after boot or `> 1.5 s` during operation, S-mode is forced OFF and the scooter falls back to locked `profile_3` (or stays at `0.0 A` if parked in Gear `0`).

---

## 6. Temperature Warning Thresholds

```lisp
(define fet-temp-limit 85.0)
(define motor-temp-limit 130.0)
```

| Variable | Default | Display Icon |
|---|---:|---|
| `fet-temp-limit` | `85.0` °C | `E09` (MOSFET over-temperature) |
| `motor-temp-limit` | `130.0` °C | `E07` (Motor over-temperature) |

---

## 7. Sound, CAN Telemetry & Debug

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

## 8. Traction Control, CAN Integration & UART Protocol

### Traction Control (`P17` / `Byte 6 Bit 2`)
VESC internal traction control (`adc-tc`) is toggled live via display `P17` (`Byte 6 Bit 2`, mask `4`):
- **`P17 = 1`:** Traction Control **ON** (`adc-tc = 1`)
- **`P17 = 0`:** Traction Control **OFF** (`adc-tc = 0`)

### Optional ESP32 / ABE Control CAN Integration (`0x0A0001`–`0x0A0005`)
The script includes optional 29-bit extended CAN handlers. By default `send_speed_can` is `0` (`OFF`), so the script runs fully standalone.

| CAN ID (Extended) | Direction | Payload & Purpose |
|---|---|---|
| `0x0A0001` | VESC → ESP32 | 1 Byte (`0`/`1`): Display light button status |
| `0x0A0002` | VESC → ESP32 | 1 Byte (`0`/`1`): Display `P01` (AmbiLight / CustomBit, `Byte 9 Bit 5`) |
| `0x0A0003` | ESP32 → VESC | 1 Byte (`0`=Off, `1`=Left, `2`=Right, `3`=Hazard) → Display arrows in `Byte 13` (Bit 6 `64` = `◄`, Bit 7 `128` = `►`) |
| `0x0A0004` | ESP32 → VESC | 1 Byte (`0`/`1`): Bidirectional light-state sync back to display (`Byte 3 Bit 1`) |
| `0x0A0005` | VESC → ESP32 | 3 Bytes (`[0..1]` `uint16` BE `km/h × 10`, `[2]` Gear `0..3` \| S-Mode `<< 4`) *(requires `send_speed_can = 1`)* |

### UART Frame Obfuscation (`encoding-key-array`)
Displays using this UART protocol expect simple byte obfuscation on ESC→LCD frames (documented in [IO-Hawk-Legacy-Info](https://github.com/aka13-404/IO-Hawk-Legacy-Info)):
- `Byte 1` of the 15-byte frame is a rolling counter (`0..255`).
- `(counter mod 128)` selects a key from the 128-byte `encoding-key-array` lookup table.
- Before computing the XOR checksum (`Byte 14`), this key is added modulo 256 to all payload bytes in `encoded-bytes` (`[3, 4, 5, 7, 8, 9, 10, 11, 12, 13]`).

For the ESP32-S3 companion controller, see **[up2smoke/ABE_Control](https://github.com/up2smoke/ABE_Control#readme)**.
