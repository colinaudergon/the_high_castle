# Cadet 1 sync generator: C port

AVR C port of the [assembly firmware](../LZXCadet1SyncGen/main.asm) for the
ATmega88A on the LZX Cadet 1. It generates PAL sync, field flags,
blanking and a clock/4 output. The original firmware is credited to Ed Leckie,
with revisions by Lars Larsen, for LZX Industries; see the
[repository README](../../README.md) for hardware, programming and license
information.

The default build assumes a **13.5 MHz** external clock. This C port is
PAL-only and does not read PC0. PB3 outputs the clock divided by four and
is shared with ISP MOSI.

## Genlock

PD0 low selects free-running operation. When PD0 is high, the firmware polls
the INT0 flag for rising edges on PD2 at Timer1 overflow. An edge can restart
the field state machine when PD4 is high and the internal half-line phase
allows it. The generator resumes at field 1 pre-active. The LED indicates
detected edges, not necessarily a
successful field restart.

This is periodic vertical correction, not continuous phase lock: edges may be
rejected, detection is quantized to a line or half-line, and horizontal sync
is not locked. The generator free-runs if no usable edges arrive.

## Optional horizontal phase buttons

The feature is disabled by default and requires a **13.5 MHz** clock.
To enable it, rebuild from the C port directory:

```sh
make clean
make ENABLE_HORIZONTAL_PHASE_BUTTONS=1
```

Connect one normally open button from PC4 to ground to shorten lines, and
another from PC5 to ground to lengthen them. The firmware enables the
internal pull-ups. Check that the board does not drive these pins before
connecting the buttons: enabling this feature repurposes the legacy PC4 and
PC5 colour-bar outputs as inputs.

After approximately 10 ms of stable input, the selected button adjusts each
full line by one clock (about 74 ns) while held. Half-lines are not adjusted.
When both buttons are held, neither adjustment is applied. These manual
adjustments change horizontal phase; they do not automatically lock it to an
external signal, and vertical genlock may also affect the resulting alignment.
Verify the output on a scope.

## Build on Linux or WSL

Install GNU Make, AVR GCC, AVR libc and AVR binutils. On Debian or Ubuntu:

```sh
sudo apt update
sudo apt install make gcc-avr avr-libc binutils-avr
```

In a Linux shell or WSL, from the repository root:

```sh
cd src/LZXCadet1SyncGen_c
make
make main.lss
```

`make` produces `build/main.elf` and `build/main.hex`; the optional second
command produces the disassembly `build/main.lss`. `make clean` removes these generated
files. See the [programming instructions](../../README.md#flashing-with-an-arduino-as-isp-and-avrdude)
for flashing `build/main.hex` and the existing fuse settings.

For a board physically fitted with a 12.288 MHz clock:

```sh
make clean
make F_CPU=12288000UL
```

`F_CPU` changes the calculated timer values, not the physical clock or fuses.
Clean before changing `F_CPU`, `ENABLE_HORIZONTAL_PHASE_BUTTONS`, or other
build settings, because Make does not track command-line variable changes. A
different clock does not by itself guarantee PAL timing compliance.

## Timing limitations

The C port preserves the assembly's PAL sync constants and state counts but is not
cycle-identical. Its Timer0 reload compensates for elapsed Timer1 cycles; the
remaining offset was calibrated for AVR GCC 14.3.0 with `-Os`. Different
compiler versions or optimization settings may change interrupt timing.
Verify blanking alignment and software-switched edges with an oscilloscope
before using this firmware as a hardware replacement.
