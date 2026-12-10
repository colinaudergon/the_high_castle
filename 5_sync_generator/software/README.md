# LZX Cadet 1 Sync Generator Firmware

Firmware for the ATmega88A sync generator on the LZX Cadet 1 (C1). It generates
PAL or NTSC composite sync, horizontal sync, vertical sync, odd/even field flags and a
blanking signal from a 13.5 MHz crystal. It can lock to an external vertical sync (genlock).

Source: `src/LZXCadet1SyncGen/main.asm` (AVR assembler, Microchip/Atmel Studio project
`src/LZXCadet1SyncGen.atsln`).

## Credits

This firmware is the original work of **LZX Industries** (LZX Cadet 1 sync generator).
The source header credits **Ed Leckie** as the author, with revisions by **Lars Larsen**.
Original repository: <https://github.com/lzxindustries/lzxcadet>.

This copy carries local modifications (see [Local modifications](#local-modifications)).
Check the original repository for the license that applies before redistributing.

## Hardware summary

| Item | Value |
|---|---|
| MCU | ATmega88A |
| Clock | 13.5 MHz crystal (`F_CPU 13500000`) |
| Line length | PAL 864 clocks (64 us), NTSC 858 clocks (63.56 us) |

### Pin map

| Pin | Name in code | Direction | Function |
|---|---|---|---|
| PB0 | `Out_nOdd_Even` | out | Odd/even field flag, inverted (software) |
| PB1 | `SyncH` (OC1A) | out | HSYNC, inverted (Timer1 PWM) |
| PB2 | `SyncC` (OC1B) | out | Composite sync, inverted (Timer1 PWM) |
| PB3 | `ClockDivideBy4Out` (OC2A) | out | Crystal clock / 4 (Timer2 toggle). Shared with ISP MOSI |
| PB4, PB5 | MISO, SCK | - | ISP programming only |
| PB6, PB7 | XTAL1, XTAL2 | - | Clock (see [Fuses](#fuse-settings-from-the-original-flash_firmwarecommand)) |
| PC0 | `NTSC_PAL_N` | in | Video standard select. High = NTSC, low = PAL. Read once at reset. No internal pull-up is enabled, so the board must pull it |
| PC3, PC4, PC5 | `LineX8`, `LineX2`, `LineX4` | out | Legacy colour-bar bits (Blue, Green, Red). Unused on the C1 board |
| PC6 | RESET | in | Reset / ISP |
| PD0 | `EXT_GENLOCK` | in | High = genlock to external sync enabled (tied to 5 V on the C1). Low = free-run |
| PD1 | `EXT_LED` | out | Genlock indicator LED |
| PD2 | `InSyncV` (INT0) | in | External vertical sync |
| PD3 | `OutBurst` (OC2B) | out | Burst gate, inverted. Configured as output but not driven by this firmware |
| PD4 | `InOdd_Even` | in | External odd/even field input |
| PD5 | `Out_nBlank` (OC0B) | out | Blanking, inverted (Timer0 PWM) |
| PD6 | `Out_Odd_nEven` | out | Odd/even field flag (software) |
| PD7 | `Out_nSyncV` | out | Vertical sync, inverted (software) |

## Firmware behavior

### Timers

| Timer | Mode | Purpose |
|---|---|---|
| Timer1 | Fast PWM mode 14, clk/1, TOP = `ICR1` | Sets line period. OC1B (CSYNC) and OC1A (HSYNC) pulse widths. Overflow ISR fires once per line (or half line) |
| Timer0 | Fast PWM mode 7, clk/8, TOP = `OCR0A` | Blanking pulse (OC0B). Reloaded at the start of every line |
| Timer2 | Fast PWM mode 7, clk/1, TOP = `OCR2A = 1`, toggle OC2A | Free-running clock/4 output on PB3 (local modification) |

### Frame state machine

`syncstate` (`r19`) counts down through the video frame. Each state has a line counter
(`Counter`, `r27:r26`). Every Timer1 overflow decrements the counter. When it hits zero
the next state is loaded.

| State | Name | Line period | CSYNC pulse |
|---|---|---|---|
| 12 | Field 1 pre-equalizing (`F1preeq`) | half line | short |
| 11 | Field 1 vertical sync (`F1vertsync`) | half line | long (27 us) |
| 10 | Field 1 post-equalizing (`F1posteq`) | half line | short |
| 9 | Field 1 pre-active (`F1preActiveVideo`) | full line | normal |
| 8 | Field 1 active (`F1ActiveVideo`) | full line | normal, blanking enabled |
| 7 | Field 1 post-active (`F1PostActiveVideo`) | full line | normal, blanking disabled |
| 6 | Field 2 pre-equalizing | half line | short |
| 5 | Field 2 vertical sync | half line | long |
| 4 | Field 2 post-equalizing | half line | short |
| 3 | Field 2 pre-active | full line | normal |
| 2 | Field 2 active | full line | normal, blanking enabled |
| 1 | Field 2 post-active | full line | normal, blanking disabled |
| 0 | wraps to state 12 | | |

Pulse and line counts per state are set at start-up from the `PAL...` or `NTSC...`
constants (for example `PALF1preeqpulses`).

### Signals

- **CSYNC (PB2)**: Timer1 OC1B. `OCR1B` is rewritten per state to short, normal or long width.
- **HSYNC (PB1)**: Timer1 OC1A. `TIM1_OCA` blanks it (keeps it low) during the equalizing and vertical sync pulses and re-enables it on active-video lines.
- **Vertical sync (PD7)** and **odd/even (PB0, PD6)**: switched in software inside the state handlers.
- **Blanking (PD5)**: Timer0 OC0B. Its compare value is `OCR0B = BlankTime >> 3`. It is set to 0xFF (no blanking) between the active video states.

### Genlock

- With PD0 low, the generator free-runs.
- With PD0 high, `TIM1_VSYNCCHECK` looks at the INT0 flag (rising edge on PD2, external vertical sync). When it sees an edge it:
  1. lights the LED on PD1,
  2. clears the `Genlock` counter,
  3. reads PD4 (odd/even) and, on an odd field, restarts the state machine (`TIM1_PAL`: jump to field 1 pre-active; NTSC: three post-equalizing pulses into field 1).
- If vertical sync is lost, `Genlock` counts up and the LED flashes at a slow rate.

### Flowchart

```mermaid
flowchart TD
    A[Reset] --> B[Init stack and pins]
    B --> C{PC0 high?}
    C -- yes --> D[NTSC setup: RNTSC]
    C -- no --> E[PAL setup: RPALx50Hz]
    D --> F[Start Timer0, Timer1, Timer2]
    E --> F
    F --> G[Enable Timer1 interrupts, sei]
    G --> H[Sleep loop]
    H -->|Timer1 overflow| I[TIM1_OVF]
    H -->|Timer1 compare A| J[TIM1_OCA: gate HSYNC]
    H -->|INT0 rising or INT1| K[VSYNC: copy PD2 to PD7]
    J --> H
    K --> H
    I --> L[Reload Timer0 for blanking]
    L --> M[Load next line period into ICR1]
    M --> N{PD0 genlock enabled?}
    N -- no --> R
    N -- yes --> O{Ext. Vsync edge seen?}
    O -- no --> R
    O -- yes --> P[LED on, clear Genlock counter]
    P --> Q{PD4 odd field?}
    Q -- yes --> S[Restart field 1 state]
    Q -- no --> R
    S --> H
    R[Decrement line counter] --> T{Counter is 0?}
    T -- no --> H
    T -- yes --> U[syncstate - 1: run state handler]
    U --> V[Set CSYNC width, line period, counter, field flags]
    V --> H
```

## Local modifications

- Timer2 now generates a **13.5 MHz / 4 = 3.375 MHz** square wave on PB3 (OC2A), free-running so its phase against Timer1 is fixed.
  - PAL (864 clocks per line, divisible by 4): constant phase against HSYNC.
  - NTSC (858 clocks per line, 2 clocks short of a multiple of 4): the phase flips by half a cycle on alternate lines. Use `OCR2A = 0` (clk/2) if you need a constant relation.
- The colour-bar timer code in Timer2 (overflow interrupt, per-line restart) is no longer enabled. `TIM2_OVF` remains in the file but is not triggered.
- Six `nop`s were added in the NTSC path of `TIM1_OVF` so the Timer0 blanking reload keeps its timing.
- PB3 is also the ISP MOSI line, so a connected programmer drives it. Disconnect the load or use a series resistor while programming.

## Building and generating the .elf

### Tools

- **Microchip Studio** (or Atmel Studio 7), which includes `avrasm2`. Alternatively, `avra` on Linux/WSL (see below).
- Microchip device pack `Microchip.ATmega_DFP` (tested with 3.6.299). `main.asm` includes `m88Adef.inc`; a copy sits next to `main.asm`. It is the ATmega88A file from the pack (`avrasm\inc\m88Adef.inc`).
- `avr-objcopy` from the AVR GNU toolchain (Microchip AVR8 GNU toolchain, or the one in the Arduino IDE).
- `avrdude` for flashing.

### 1. Assemble to .hex

In Studio open `src/LZXCadet1SyncGen.atsln` and press **F7**. Output is in
`src/LZXCadet1SyncGen/Debug/` (`.hex`, `.obj`, `.lss`, `.map`).

From a command line instead:

```
avrasm2 -fI -I src\LZXCadet1SyncGen src\LZXCadet1SyncGen\main.asm -o LZXCadet1SyncGen.hex -l LZXCadet1SyncGen.lss
```

`avrasm2.exe` is in Studio's `AVRAssembler` folder. The `-I` path must contain `m88Adef.inc`.

> The `.hex`/`.obj` files already in `Debug/` may predate the Timer2 divider change.
> Rebuild before flashing.

#### Alternative: build with avra (Linux, WSL, no Studio)

`avra` (`sudo apt install avra`) does not accept the `avrasm2` syntax (`/* */` comments,
`#define` expressions), so `tools/avra_port.py` first converts the source into a temporary file.
The original `main.asm` is not modified.

```
cd src/LZXCadet1SyncGen
python3 ../../tools/avra_port.py main.asm /tmp/main_avra.asm
cp m88Adef.inc /tmp/
cd /tmp
avra -I . -l main.lst -o main.hex main_avra.asm
```

Output is `main.hex` plus the listing `main.lst`. About 13 "already assigned" register
warnings and the ignored `PRAGMA` messages from `m88Adef.inc` are expected.

Verification: the original, unmodified Cadet 1 `main.asm` assembled this way produces a hex
file identical byte-for-byte (1030 bytes) to the `avrasm2` build in `Debug/`.

Limitations:
- avra has no floating point, so the script rewrites the one float constant (`F_CPU*2.54/1000000`) as an integer expression.
- avra ignores the `.device` pragma, so it does no address range checks.

### Standalone C version

`src\LZXCadet1SyncGen_c\main.c` is a separate AVR C port; the assembly project is
unchanged. It generates PAL only and does not read PC0. It keeps the PAL state counts,
sync-width constants, polled genlock and free-running clock/4 output. The default clock remains
13.5 MHz. It does not add the scanline/glitch button discussed separately.
See the [C port README](src/LZXCadet1SyncGen_c/README.md) for Linux/WSL build
instructions and genlock details.

Build with AVR GCC, avr-libc, AVR binutils and GNU Make on your PATH:

```powershell
cd src\LZXCadet1SyncGen_c
make
make main.lss
```

The outputs are `build\main.elf`, `build\main.hex` and the optional disassembly
`build\main.lss`. Flash `build\main.hex` using the same programmer and fuse settings as the assembly version.
To build for a physically fitted 12.288 MHz clock:

```powershell
make clean
make F_CPU=12288000UL
```

Changing `F_CPU` changes timer counts, not the hardware clock, and does not guarantee
PAL compliance at the new frequency. Clean before changing build settings.

The C version uses normal compiler-generated interrupt handlers, not inline assembly
or cycle-counted delay loops. Timer0's per-line reload compensates for elapsed Timer1
cycles instead of copying the assembly's fixed reload values. The remaining phase
offsets account for the calculation/write delay with AVR GCC 14.3.0 at `-Os`; changing
the compiler or optimization can change that delay. Verify blanking alignment and
software-switched edges on an oscilloscope before using this as a hardware replacement.
Timer periods and programmed pulse widths remain hardware-controlled. Timers are
configured while held stopped and then released together; Timer2 starts at zero
rather than inheriting the assembly's legacy colour-bar preload.

### 2. Convert to .elf

`avrasm2` does not produce an ELF, so convert the hex:

```
avr-objcopy -I ihex -O elf32-avr LZXCadet1SyncGen.hex LZX-C1-SW-V1.0.elf
```

The ELF contains the program bytes only, with no symbols or debug info. If avrdude rejects
the ELF, flash the `.hex` directly instead (`-U flash:w:LZXCadet1SyncGen.hex:i`).

## Flashing with an Arduino as ISP and avrdude

### 1. Make the Arduino a programmer

Upload the **ArduinoISP** example sketch (File > Examples > 11.ArduinoISP) to an Arduino Uno or Nano.

### 2. Wire it to the ATmega88A

| Arduino | ATmega88A | Pin |
|---|---|---|
| D10 | RESET (PC6) | 1 |
| D11 | MOSI (PB3) | 17 |
| D12 | MISO (PB4) | 18 |
| D13 | SCK (PB5) | 19 |
| 5V | VCC | 7, 20 |
| GND | GND | 8, 22 |

Power the board from the Arduino, or share the ground if the board has its own supply.
The crystal must be fitted, because the fuses below select the crystal oscillator.

### 3. Run avrdude

The original `flash_firmware.command` (usbasp programmer) is:

```
avrdude -V -p m88p -c usbasp -P usb -B 1 -U flash:w:LZX-C1-SW-V1.0.elf -U efuse:w:0xF9:m -U hfuse:w:0xDF:m -U lfuse:w:0xFF:m
```

With an Arduino as ISP, replace the programmer options (`-c`, `-P`, `-B`) and keep the
rest. The Arduino speaks `stk500v1` at 19200 baud:

```
avrdude -V -p m88p -c stk500v1 -P COM3 -b 19200 -U flash:w:LZX-C1-SW-V1.0.elf -U efuse:w:0xF9:m -U hfuse:w:0xDF:m -U lfuse:w:0xFF:m
```

Replace `COM3` with the Arduino's port (Linux: `/dev/ttyUSB0`; macOS: `/dev/cu.usbmodem*`).

Flag notes:

| Flag | Meaning |
|---|---|
| `-V` | Skip verification after writing |
| `-p m88p` | Part. This is ATmega88P/PA, copied from the original script. The ATmega88A has signature `1E 93 0A`, while `m88p` expects `1E 93 0F`. If avrdude reports a signature mismatch, use `-p m88` (same signature as the 88A), or `-p m88a` on avrdude 7 and later |
| `-c usbasp -P usb -B 1` | Original USBasp programmer, with bit clock period 1 us |
| `-c stk500v1 -P <port> -b 19200` | Arduino as ISP |
| `-U flash:w:<file>.elf` | Write the program (avrdude detects ELF automatically) |
| `-U efuse:w:0xF9:m`, `hfuse` `0xDF`, `lfuse` `0xFF` | Write the fuse bytes |

### Fuse settings (from the original `flash_firmware.command`)

| Fuse | Value | Meaning |
|---|---|---|
| lfuse | `0xFF` | Low-power crystal oscillator 8-16 MHz, slow start-up (SUT = 11), CKDIV8 off, CKOUT off |
| hfuse | `0xDF` | ISP enabled (SPIEN), RESET pin enabled, debugWIRE off, WDT not forced on, EEPROM preserved on erase, brown-out detection disabled |
| efuse | `0xF9` | Boot reset vector disabled, boot size 1024 words |

Because the low fuse selects a crystal oscillator, **PB6 and PB7 are XTAL1/XTAL2** on a
board programmed this way. A blank ATmega88A uses its internal 8 MHz oscillator with CKDIV8,
so it can be programmed without the crystal fitted. After the lfuse write, the crystal
must be running for later programming sessions.

Check the fuses with `avrdude -p m88 -c stk500v1 -P COM3 -b 19200 -U lfuse:r:-:h -U hfuse:r:-:h -U efuse:r:-:h`.

### Troubleshooting

- `Yikes! Invalid device signature`: see the `-p` note above.
- `not in sync` / timeouts with Arduino: make sure ArduinoISP is on the board, and try a 10 uF capacitor between the Arduino RESET and GND to stop the Arduino from auto-resetting (remove it when uploading the sketch).
- If PB3 (OC2A) is connected to external hardware, disconnect it while programming.
