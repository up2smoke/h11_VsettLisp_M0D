;;;;;;;;;;;;;;;;;
;;;v29.11.2026;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;                       User settings                                  ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;"Profile" settings: max-speed (km,h), motor-current
; Kmh get rounded stupidly to m/s
(define profile_1 (list 15 50))
(define profile_2 (list 19 70))
(define profile_3 (list 21 85))
(define profile_S1 (list 25 70))
(define profile_S2 (list 50 85))
(define profile_S3 (list 150 100))

;;;Set the id of the other VESC (no, not doing that automatically, for your safety)
(define can_slave_id_list (list 61))

;;; Dual-motor power split – front and rear independently configurable via Display P-settings
;;;
;;;   P12  (Byte 11 Bits 0-2, display-powerstart):  Rear Motor  (Master / local, conf-set)
;;;     Display shows 1-5, sends raw = visible value - 1  (0-based)
;;;     raw 0   =   0% of profile current  (Display P12=1)
;;;     raw 1   =  25% of profile current  (Display P12=2)
;;;     raw 2   =  50% of profile current  (Display P12=3)
;;;     raw 3   =  75% of profile current  (Display P12=4)
;;;     raw 4   = 100% of profile current  (Display P12=5)
;;;
;;;   P11  (Byte 11 Bits 3-5, display-eabs):  Front Motor  (Slave via CAN)
;;;     Display shows 0-5, sends raw = visible value  (1:1)
;;;     raw 0   = disabled -> front gets full profile current
;;;     raw 1   =   0% of profile current  (Front off)
;;;     raw 2   =  25% of profile current
;;;     raw 3   =  50% of profile current
;;;     raw 4   =  75% of profile current
;;;     raw 5   = 100% of profile current
;;;
;;;   Examples with 85A profile (Gear 3):
;;;     P11=5, P12=5 -> Front=85A,    Rear=85A
;;;     P11=5, P12=2 -> Front=85A,    Rear=21.25A
;;;     P11=2, P12=5 -> Front=21.25A, Rear=85A
;;;     P11=1, P12=5 -> Front=0A,     Rear=85A  (Rear only)
;;;     P11=0        -> Front gets full profile current (no P11 limit)




;;;P06 and P07 set in display (important for speed calc)
(define p06 10)
(define p07 30) ;Should be same as magnets in vesc
(define speed-factor (/ (* p07 1.52069) (* p06 3.1415 0.0254)))

;;; Police Mode & S-Mode Settings
;;; Police Mode protects S-mode (boots locked, hidden unlock combo, instant ADC1+ADC2 exit, watchdog fallback)
;;; Combo to unlock S-mode when turning light ON via the display light button
(define gear-key [1 2 3 2 3 2 3])
(define adc-threshold 1.2)         ; ADC2 threshold for "pressed"
                                   ; Must sit between noise max (~0.7V) and brake start voltage (2.33V)
(define adc-hold-exit-time 0.25)   ; Seconds to hold ADC1+ADC2 to exit S-mode

;;; ADC2 Polarity
;;; 1 = active low  (pull-up, VESC inverted: lever pulls voltage down -> "pressed" when < adc-threshold)
;;; 0 = active high (standard:              lever pulls voltage up   -> "pressed" when > adc-threshold)
(define adc2-active-low 1)

;;; Display Indicator Thresholds
(define fet-temp-limit 85.0)       ; FET temperature threshold for E09 indicator (deg C)
(define motor-temp-limit 130.0)    ; Motor temperature threshold for E07 indicator (deg C)
;;; Dual-Motor icon: enabled automatically when both P11 and P12 are active

;;; Sound Settings
(define boot_sound 0)              ; 1 = BootSound ON   | 0 = Silent on startup
(define unlock_sound 0)            ; 1 = UnlockSound ON | 0 = Silent on S-mode activation

;;; WLED Speed Telemetry via CAN (EID 0x0A0005)
(define send_speed_can 0)          ; 1 = Send speed (km/h x10) to ESP32/WLED via CAN | 0 = Off

;Stuff below this line is for nerds, don't touch it if you don't know what you are doing
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;;;UART configuration on COM-Port
;;;Refer to https://github.com/aka13-404/IO-Hawk-Legacy-Info for protocol details
(uart-start 1200)
(define display-packet (bufcreate 16)); No idea why it does not work with 15
(define last-display-packet (bufcreate 16))

(define packet-length 15)

(define esc-packet (bufcreate 15))
(bufset-u8 esc-packet 0 0x36) ;Esc header

;;; Vsett LT-01 ESC->LCD obfuscation key table (128 entries, reverse-engineered in IO-Hawk-Legacy-Info).
;;; Indexed by (frame-counter mod 128) from byte 1; the key is added mod 256 to encoded-bytes before the XOR CRC.
(define encoding-key-array [
    0x5e 0x23 0x5c 0x21 0x2a 0x2f 0x28 0x2d 0x26 0x2b 0x24 0x29 0x52 0x57 0x50 0x55
    0x4e 0x53 0x4c 0x51 0x5a 0x5f 0x58 0x5d 0x56 0x5b 0x54 0x59 0x02 0x07 0x00 0x05
    0x3e 0x03 0x3c 0x01 0x0a 0x0f 0x08 0x0d 0x06 0x0b 0x04 0x09 0x32 0x37 0x30 0x35
    0x2e 0x33 0x2c 0x31 0x3a 0x3f 0x38 0x3d 0x36 0x3b 0x34 0x39 0x62 0x67 0x60 0x65
    0x1e 0x63 0x1c 0x61 0x6a 0x6f 0x68 0x6d 0x66 0x6b 0x64 0x69 0x12 0x17 0x10 0x15
    0x0e 0x13 0x0c 0x11 0x1a 0x1f 0x18 0x1d 0x16 0x1b 0x14 0x19 0x42 0x47 0x40 0x45
    0x7e 0x43 0x7c 0x41 0x4a 0x4f 0x48 0x4d 0x46 0x4b 0x44 0x49 0x72 0x77 0x70 0x75
    0x6e 0x73 0x6c 0x71 0x7a 0x7f 0x78 0x7d 0x76 0x7b 0x74 0x79 0x22 0x27 0x20 0x25])

(define encoded-bytes [ 3 4 5 7 8 9 10 11 12 13 ])



;;; Convert human-readable speed into m/s speed
(setix profile_1 0 (/ (ix profile_1 0) 3.6))
(setix profile_2 0 (/ (ix profile_2 0) 3.6))
(setix profile_3 0 (/ (ix profile_3 0) 3.6))
(setix profile_S1 0 (/ (ix profile_S1 0) 3.6))
(setix profile_S2 0 (/ (ix profile_S2 0) 3.6))
(setix profile_S3 0 (/ (ix profile_S3 0) 3.6))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;                    Debug stuff                                       ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
(define debug 0)

(defun print-bytes (x)
    (progn
        (var debug-print-packet "")
        (looprange each 0 packet-length
                (setvar 'debug-print-packet (str-merge debug-print-packet (str-from-n (bufget-u8 x each)) " "))
        )
        (print debug-print-packet)
    )
)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;



;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;       Converting data from vesc for the display functions            ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;;; Speed display (clamp >= 0 to prevent uint16 underflow when pushing backwards)
(defun speed-calc ()
    (progn
        (var s (* (get-speed) speed-factor))
        (if (< s 0) 0 s)
    )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;



;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;       Converting data from display for the vesc functions            ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;Gets gear number and applies changes
;Checks if gears have changed; If they changed, change some modes.
(define last-gear -1)
(define last-light 0)
(define last-light-btn 0)
(define last-light-sent -1)
(define last-ambi-sent -1)
(define last-tc-state -1)
(define profile_S_switch 0)
(define last-s-switch 0)
(define esp-blinker-state 0)       ; Indicator state from ESP (0=Off, 1=Left, 2=Right, 3=Hazard)

;;; Watchdog & fallback for display communication
(define boot-time (systime))            ; Boot timestamp
(define boot-grace-time 4.0)           ; 4.0s grace window at boot for display startup & park detection
(define last-display-rx-time 0)        ; Timestamp of last valid display packet
(define display-data-ok 0)             ; 1 once display has sent valid packets
(define fallback-applied 0)            ; 1 when safety fallback is active
(define last-fallback-time 0)          ; Timestamp of last fallback apply

;;; S-Mode: Gear sequence history (matches gear-key when unlocking via display light button)
(define gear-history-array (bufcreate (buflen gear-key)))

;;; S-Mode: ADC1+ADC2 Hold Exit
(define adc-hold-start 0)
(define adc-hold-active 0)
(define s-mode-exit-armed 0)       ; Prevents immediate exit while still holding brake/throttle

;;; Display Parameters (parsed from LCD->ESC Byte 11)
(define display-powerstart 4)      ; PowerStart raw: 0-4 = Level 1-5 (Rear, default: 4 = 100%)
(define display-eabs 5)            ; E-ABS raw:      0-5 = Level 0-5 (Front, default: 5 = 100%)

;;; Dual-Motor: last applied profile current + change detection
(define current-profile-amps 0)    ; Last applied profile current (0 in Park mode)
(define last-eabs-apply 255)       ; Last applied E-ABS value
(define last-powerstart-apply 255) ; Last applied PowerStart value


(defun apply-gear-profile (gear s-mode)
    (cond
        ;; Park Mode (P on display) -> Lock both motors at 0.0A
        ((= gear 0)
            (progn
                (setvar 'current-profile-amps 0)
                (conf-set 'l-current-max 0.0)
                (loopforeach i can_slave_id_list
                    (can-cmd i "(conf-set 'l-current-max 0.0)")
                )
            )
        )
        ((= gear 5) ; Gear 1
            (if (= s-mode 0)
                (apply-profile (ix profile_1 0) (ix profile_1 1) can_slave_id_list)
                (apply-profile (ix profile_S1 0) (ix profile_S1 1) can_slave_id_list)
            )
        )
        ((= gear 10) ; Gear 2
            (if (= s-mode 0)
                (apply-profile (ix profile_2 0) (ix profile_2 1) can_slave_id_list)
                (apply-profile (ix profile_S2 0) (ix profile_S2 1) can_slave_id_list)
            )
        )
        ((= gear 15) ; Gear 3
            (if (= s-mode 0)
                (apply-profile (ix profile_3 0) (ix profile_3 1) can_slave_id_list)
                (apply-profile (ix profile_S3 0) (ix profile_S3 1) can_slave_id_list)
            )
        )
        (t ; Unknown / unrecognized gear -> always enforce locked Gear 3
            (progn
                (setvar 'profile_S_switch 0)
                (apply-profile (ix profile_3 0) (ix profile_3 1) can_slave_id_list)
            )
        )
    )
)

(defun gear-calc (gear light-turned-on-by-btn)
    (progn
        ;; Record gear changes (1/2/3) while in normal mode for S-mode combo unlock
        (if (and (= profile_S_switch 0) (!= last-gear gear))
            (cond
                ((= gear 5)  (gear-history 1))
                ((= gear 10) (gear-history 2))
                ((= gear 15) (gear-history 3))
            )
        )

        ;; Unlock S-mode when gear-key matches and light is switched ON via display light button
        (if (and (= profile_S_switch 0) (= light-turned-on-by-btn 1) (eq gear-key gear-history-array))
            (progn
                (setvar 'profile_S_switch 1)
                (reset-gear-history)
                (setvar 'adc-hold-active 0)
                (setvar 's-mode-exit-armed 0)
                (if (= unlock_sound 1)
                    (spawn 100 play-unlock-sound)
                )
            )
        )

        ;; Handle gear, park, or S-mode changes (single central apply point in normal operation)
        (var s-mode profile_S_switch)
        (if (or (!= last-gear gear) (!= s-mode last-s-switch))
            (progn
                (setvar 'last-gear gear)
                (setvar 'last-s-switch s-mode)
                (apply-gear-profile gear s-mode)
            )
        )
    )
)
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;                            Service functions                         ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;


;;; Checksum function
(defun crc-calc (x)
    (progn
        (var crc 0) ; checksum resets each loop
        (looprange each 0 (- packet-length 1)
            (setvar 'crc (bitwise-xor crc (bufget-u8 x each)))
        )
        crc
    )
)

;;;Function to apply speed and current to local and all specified vescs simultaneously
(defun apply-profile (speed-ms current can_slave_id_list)
    (progn
        (setvar 'current-profile-amps current)
        (var rear-current (* current (p12-factor display-powerstart)))
        (var front-current (* current (p11-factor display-eabs)))

        (conf-set 'max-speed speed-ms)
        (conf-set 'l-current-max rear-current)

        (loopforeach i can_slave_id_list
            (can-cmd i (str-merge "(progn (conf-set 'max-speed " (str-from-n speed-ms) ") (conf-set 'l-current-max " (str-from-n front-current) "))"))
        )
    )
)

;;; Scaling functions
;;;
;;; P11 (display-eabs, bits 3-5, display sends visible value 1:1):
;;;   raw 0 = disabled -> full profile current
;;;   raw 1=0% | raw 2=25% | raw 3=50% | raw 4=75% | raw 5=100%
(defun p11-factor (raw)
    (cond
        ((= raw 0) 1.0)   ; disabled = full profile current
        ((= raw 1) 0.0)   ; 0%
        ((= raw 2) 0.25)  ; 25%
        ((= raw 3) 0.5)   ; 50%
        ((= raw 4) 0.75)  ; 75%
        ((= raw 5) 1.0)   ; 100%
        (t 1.0)           ; fallback: full current
    )
)

;;; P12 (display-powerstart, bits 0-2, display shows 1-5 -> sends 0-based raw 0-4):
;;;   raw 0=0% | raw 1=25% | raw 2=50% | raw 3=75% | raw 4=100%
(defun p12-factor (raw)
    (cond
        ((= raw 0) 0.0)   ; 0%
        ((= raw 1) 0.25)  ; 25%
        ((= raw 2) 0.5)   ; 50%
        ((= raw 3) 0.75)  ; 75%
        ((= raw 4) 1.0)   ; 100%
        (t 0.0)           ; fallback
    )
)

(defun set-current-split (current can_slave_id_list)
    (progn
        (setvar 'current-profile-amps current)

        ; P12 = display-powerstart (bits 0-2, 0-based) -> Rear motor (Master/local)
        ; P12=1(raw=0)=0% | P12=2(raw=1)=25% | ... | P12=5(raw=4)=100%
        (var rear-current (* current (p12-factor display-powerstart)))
        (conf-set 'l-current-max rear-current)

        ; P11 = display-eabs (bits 3-5, 1:1) -> Front motor (Slave via CAN)
        ; P11=0=full profile current | P11=1=0% | P11=2=25% | ... | P11=5=100%
        (var front-current (* current (p11-factor display-eabs)))
        (loopforeach i can_slave_id_list
            (can-cmd i (str-merge "(conf-set 'l-current-max " (str-from-n front-current) ")"))
        )

        (if (= debug 1)
            (print (str-merge "[DBG] Rear(P12)=" (str-from-n rear-current)
                              "A raw=" (str-from-n display-powerstart)
                              "  Front(P11)=" (str-from-n front-current)
                              "A raw=" (str-from-n display-eabs)))
        )
    )
)

;;; Gear history helpers for S-mode combo unlock
(defun reset-gear-history ()
    (looprange each 0 (buflen gear-history-array)
        (bufset-u8 gear-history-array each 0)
    )
)

(defun gear-history (gear)
    (progn ;Shifts values left, writes last value to the rightmost place
        (var last-idx (- (buflen gear-history-array) 1))
        (looprange each 0 last-idx
            (bufset-u8 gear-history-array each (bufget-u8 gear-history-array (+ each 1)))
        )
        (bufset-u8 gear-history-array last-idx gear)
    )
)

(reset-gear-history)



;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;



;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;;                        Reader and Writer                             ;;;
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;;;Writer - writes to display
(defun writer ()
    (progn
        (var counter 0)
        (var enc-key 0)
        (loopwhile t
            (progn
                ; Header and counter in byte 0 & byte 1
                (bufset-u8 esc-packet 0 0x36)
                (setvar 'counter (bufget-u8 esc-packet 1))
                (if (< counter 255) (bufset-u8 esc-packet 1 (+ counter 1)) (bufset-u8 esc-packet 1 0))

                ;Speed Byte 7 & 8
                (bufset-u16 esc-packet 7 (speed-calc))

                ; Send VESC speed & gear/S-mode over CAN (EID 0x0A0005)
                (if (= send_speed_can 1)
                    (progn
                        (var sk (* (get-speed) 36))
                        (bufset-u16 speed-can-pkt 0 (if (< sk 0) 0 (if (> sk 2500) 2500 sk)))
                        (bufset-u8 speed-can-pkt 2 (bitwise-or (if (< last-gear 0) 0 (/ last-gear 5)) (if (= profile_S_switch 1) 16 0)))
                        (can-send-eid 0x0A0005 speed-can-pkt)
                    )
                )

                ;;; Watchdog: no display data detected (boot timeout > 4.0s or RX timeout > 1.5s) ;;;
                (if (or (and (= display-data-ok 0) (> (secs-since boot-time) boot-grace-time))
                        (and (= display-data-ok 1) (> (secs-since last-display-rx-time) 1.5)))
                    (progn
                        ;; Force-disable S-mode
                        (setvar 'profile_S_switch 0)
                        (setvar 'last-s-switch 0)
                        (setvar 'adc-hold-active 0)
                        (setvar 's-mode-exit-armed 0)
                        (reset-gear-history)
                        ;; Park guard: if scooter was parked (last-gear == 0), stay locked at 0.0A!
                        ;; Otherwise fall back to locked Gear 3 on first trigger + every 5s.
                        (if (or (= fallback-applied 0) (> (secs-since last-fallback-time) 5.0))
                            (progn
                                (if (and (= display-data-ok 1) (= last-gear 0))
                                    (apply-gear-profile 0 0)
                                    (progn
                                        (setvar 'last-gear 15)
                                        (apply-profile (ix profile_3 0) (ix profile_3 1) can_slave_id_list)
                                    )
                                )
                                (setvar 'fallback-applied 1)
                                (setvar 'last-fallback-time (systime))
                            )
                        )
                    )
                    ;; Valid display communication active -> clear fallback flag
                    (if (= display-data-ok 1)
                        (setvar 'fallback-applied 0)
                    )
                )

                ;; Sample ADC1 (throttle) and ADC2 (brake) once per cycle
                (var adc1-active (if (> (get-adc 0) adc-threshold) 1 0))
                (var adc2-raw (get-adc 1))
                (var adc2-active (if (= adc2-active-low 1)
                                     (if (< adc2-raw adc-threshold) 1 0)
                                     (if (> adc2-raw adc-threshold) 1 0)))

                ;;; S-Mode Hold-Exit (when Profile_S = 1):
                ;;; Arm only after throttle or brake was released once,
                ;;; then hold ADC1 + ADC2 together for adc-hold-exit-time (0.25s)
                (if (= profile_S_switch 1)
                    (if (or (= adc1-active 0) (= adc2-active 0))
                        (progn
                            (setvar 's-mode-exit-armed 1)
                            (setvar 'adc-hold-active 0)
                        )
                        (if (= s-mode-exit-armed 1)
                            (if (= adc-hold-active 0)
                                (progn
                                    (setvar 'adc-hold-active 1)
                                    (setvar 'adc-hold-start (systime))
                                )
                                (if (>= (secs-since adc-hold-start) adc-hold-exit-time)
                                    (progn
                                        (setvar 'profile_S_switch 0)
                                        (setvar 'adc-hold-active 0)
                                        (setvar 's-mode-exit-armed 0)
                                        (reset-gear-history)
                                    )
                                )
                            )
                        )
                    )
                )
                ;;; End S-Mode Hold-Exit ;;;

                ;;; Set Display Indicators ;;;

                ;; Byte 4: (!)-icon (Bit 5 = 32) directly on ADC2 press (without extra 200ms lag)
                (bufset-u8 esc-packet 4 (if (= adc2-active 1) 32 0))

                ;; Byte 3: Status icons (build from zero)
                (var byte3-val 0)
                ;; Cruise icon (Bit 2 = 4): lit whenever S-mode is active (all gears)
                (if (= profile_S_switch 1)
                    (setvar 'byte3-val (bitwise-or byte3-val 4))
                )
                ;; Light icon (Bit 1 = 2)
                (if (= last-light 1)
                    (setvar 'byte3-val (bitwise-or byte3-val 2))
                )
                ;; E07: Motor Overtemp -> Bit 0 (Value 1)
                (if (> (get-temp-mot) motor-temp-limit)
                    (setvar 'byte3-val (bitwise-or byte3-val 1))
                )
                ;; E09: FET Overtemp -> Bit 4 (Value 16)
                (if (> (get-temp-fet) fet-temp-limit)
                    (setvar 'byte3-val (bitwise-or byte3-val 16))
                )
                (bufset-u8 esc-packet 3 byte3-val)
                ;; Byte 5: Dual-Mode icon (Bit 5 = 32)
                ;; Active when both Front (P11 != 1) and Rear (P12 raw > 0) are enabled.
                (var byte5-val 0)
                (if (and (!= display-eabs 1) (> display-powerstart 0))
                    (setvar 'byte5-val 32)
                )
                (bufset-u8 esc-packet 5 byte5-val)

                ;; Byte 13: Turn signals (from ESP CAN EID 0x0A0003: 0=Off, 1=Left, 2=Right, 3=Hazard)
                (var byte13-val 0)
                (if (or (= esp-blinker-state 1) (= esp-blinker-state 3))
                    (setvar 'byte13-val (bitwise-or byte13-val 64))   ; Bit 6 = 64  (Left indicator)
                )
                (if (or (= esp-blinker-state 2) (= esp-blinker-state 3))
                    (setvar 'byte13-val (bitwise-or byte13-val 128))  ; Bit 7 = 128 (Right indicator)
                )
                (bufset-u8 esc-packet 13 byte13-val)

                ;;; End Display Indicators ;;;

                ;Encoding the
                ;Step 1 - get encoding key from table
                (if (< (bufget-u8 esc-packet 1) 128)
                    (setvar 'enc-key (bufget-u8 encoding-key-array (bufget-u8 esc-packet 1)))
                    (setvar 'enc-key (bufget-u8 encoding-key-array (- (bufget-u8 esc-packet 1) 128)))
                )
                ;Step 2 - apply encoding key to every encoded byte
                (looprange each 0 (buflen encoded-bytes) (bufset-u8 esc-packet (bufget-u8 encoded-bytes each) (+ (bufget-u8 esc-packet (bufget-u8 encoded-bytes each)) enc-key)))

                ;Calculate checksum
                (bufset-u8 esc-packet 14 (crc-calc esc-packet))
                

                (uart-write esc-packet)
                (sleep 0.05);No idea why it is necessary; Breaks
                ;Send packet to display
                (bufclear esc-packet 0 2)

                (yield 150000)
                ;;;Writer end

            )
        )
    )
)

;;;Reader
(defun reader ()
    (progn
        (var prev-byte 0)
        (loopwhile t
            (progn
                ;; Sliding window sync on header 0x01 0x03 (does not lose sync on repeated 0x01)
                (uart-read-bytes display-packet 1 0)
                (var cur-byte (bufget-u8 display-packet 0))
                (if (and (= prev-byte 1) (= cur-byte 3))
                    (progn
                        (bufset-u8 display-packet 0 1)
                        (bufset-u8 display-packet 1 3)
                        (setvar 'prev-byte 0)
                        (uart-read-bytes display-packet 13 2)
                        (if (= (bufget-u8 display-packet 14) (crc-calc display-packet))
                            (progn
                                ;; Valid display packet received -> refresh watchdog
                                (setvar 'last-display-rx-time (systime))
                                (setvar 'display-data-ok 1)

                                ;; Read P06 (wheel diameter, byte 13) and P07 (pole pairs/magnets, byte 12) dynamically
                                (var new-p07 (bufget-u8 display-packet 12))
                                (var new-p06 (bufget-u8 display-packet 13))
                                (if (and (> new-p06 0) (> new-p07 0))
                                    (if (or (!= new-p06 p06) (!= new-p07 p07))
                                        (progn
                                            (setvar 'p06 new-p06)
                                            (setvar 'p07 new-p07)
                                            (setvar 'speed-factor (/ (* p07 1.52069) (* p06 3.1415 0.0254)))
                                        )
                                    )
                                )

                                ;; Light button (Byte 9 Bit 3) with edge-triggered toggle
                                (var light-btn-raw (if (= 8 (bitwise-and 8 (bufget-u8 display-packet 9))) 1 0))
                                (var light-turned-on-by-btn 0)
                                (if (and (= light-btn-raw 1) (= last-light-btn 0))
                                    (if (= last-light 0)
                                        (progn
                                            (setvar 'last-light 1)
                                            (setvar 'light-turned-on-by-btn 1)
                                        )
                                        (setvar 'last-light 0)
                                    )
                                )
                                (setvar 'last-light-btn light-btn-raw)

                                ;; Parse Byte 11 before gear-calc so P11/P12 apply immediately on gear shifts
                                (setvar 'display-powerstart (bitwise-and (bufget-u8 display-packet 11) 7))
                                (setvar 'display-eabs (/ (bitwise-and (bufget-u8 display-packet 11) 56) 8))

                                ;; Apply gear, park mode, and S-mode
                                (var prev-gear last-gear)
                                (gear-calc (bufget-u8 display-packet 4) light-turned-on-by-btn)

                                ;; Re-apply when P11/P12 changed (without gear change, and never in Park mode)
                                (if (or (!= display-eabs last-eabs-apply) (!= display-powerstart last-powerstart-apply))
                                    (progn
                                        (setvar 'last-eabs-apply display-eabs)
                                        (setvar 'last-powerstart-apply display-powerstart)
                                        ;; Only resend if gear did not change (otherwise already applied via gear-calc)
                                        (if (and (= prev-gear last-gear) (> current-profile-amps 0) (!= last-gear 0))
                                            (set-current-split current-profile-amps can_slave_id_list)
                                        )
                                    )
                                )

                                ;; DEBUG SCANNER (Active when debug = 1)
                                (if (= debug 1)
                                    (progn
                                        (var packet-changed 0)
                                        (looprange each 3 13
                                            (if (!= each 5)
                                                (if (!= (bufget-u8 display-packet each) (bufget-u8 last-display-packet each))
                                                    (setvar 'packet-changed 1)
                                                )
                                            )
                                        )
                                        (if (= packet-changed 1)
                                            (progn
                                                (print "--- P-Settings / State Changed ---")
                                                (print-bytes display-packet)
                                                (looprange each 3 13 (bufset-u8 last-display-packet each (bufget-u8 display-packet each)))
                                            )
                                        )
                                    )
                                )

                                ;; Send Light status via CAN to ESP (EID 0x0A0001)
                                (if (!= last-light last-light-sent)
                                    (progn
                                        (can-send-eid 0x0A0001 (list last-light))
                                        (setvar 'last-light-sent last-light)
                                    )
                                )

                                ;; Send AmbiLight (P01) via CAN to ESP (EID 0x0A0002)
                                (var ambi-active (if (= 32 (bitwise-and 32 (bufget-u8 display-packet 9))) 1 0))
                                (if (!= ambi-active last-ambi-sent)
                                    (progn
                                        (can-send-eid 0x0A0002 (list ambi-active))
                                        (setvar 'last-ambi-sent ambi-active)
                                    )
                                )

                                ;; Traction Control (Byte 6 Bit 2, mask 4 / P17) -> Traction Control (adc-tc)
                                (var tc-active (if (= 4 (bitwise-and 4 (bufget-u8 display-packet 6))) 1 0))
                                (if (!= tc-active last-tc-state)
                                    (progn
                                        (if (= tc-active 1)
                                            (conf-set 'adc-tc 1)  ; Bit 2 = 1 (P17 ON)  -> TC ON
                                            (conf-set 'adc-tc 0)  ; Bit 2 = 0 (P17 OFF) -> TC OFF
                                        )
                                        (setvar 'last-tc-state tc-active)
                                    )
                                )

                                (yield 5000)
                            )
                            ;; CRC error: yield briefly so CPU does not spin on line noise
                            (yield 5000)
                        )
                    )
                    (setvar 'prev-byte cur-byte)
                )
            )
        )
    )
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Kim Possible BootSound by s1m0n
(defun kp-pulse (f d s)
    (progn
        (foc-beep f d 20.0)
        (foc-beep (* f 2) d 16.0)
        (foc-beep (* f 3) d 13.0)
        (looprange k 0 3 (foc-beep 4750 0.005 16.0))
        (if (> s 0) (sleep s))
    )
)
(defun play-boot-sound ()
    (progn
        (kp-pulse 787.5 0.068 0.020)
        (kp-pulse 787.5 0.068 0.020)
        (kp-pulse 938.3 0.068 0.010)
        (kp-pulse 787.5 0.083 0)
    )
)

(defun play-unlock-sound ()
    (looprange k 0 2
        (progn
            (foc-beep 650  0.085 6.0)
            (foc-beep 1950 0.085 11.0)
            (foc-beep 3250 0.085 22.0)
            (if (= k 0) (sleep 0.001))
        )
    )
)

;;; CAN event handler for ESP32 telemetry: Turn signals (0x0A0003) & Light sync (0x0A0004)
(defun can-event-handler ()
    (loopwhile t
        (recv
            ((event-can-eid (? id) . (? data))
                (progn
                    (if (and (= id 0x0A0003) (>= (buflen data) 1))
                        (setvar 'esp-blinker-state (bufget-u8 data 0))
                    )
                    (if (and (= id 0x0A0004) (>= (buflen data) 1))
                        (progn
                            (var esp-lgt (if (!= (bufget-u8 data 0) 0) 1 0))
                            (setvar 'last-light-sent esp-lgt)
                            (setvar 'last-light esp-lgt)
                        )
                    )
                )
            )
            (_ nil)
        )
    )
)

;;; Speed telemetry CAN buffer (EID 0x0A0005, sent in writer)
(define speed-can-pkt (bufcreate 3))

;Starts reader, writer, CAN event handler and asynchronous boot sound
(spawn 150 reader)
(spawn 150 writer)
(event-register-handler (spawn 150 can-event-handler))
(event-enable 'event-can-eid)

(if (= boot_sound 1)
    (spawn 100 play-boot-sound)
)