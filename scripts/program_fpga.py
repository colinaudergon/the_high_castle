#!/usr/bin/env python3
"""Program a Cyclone 10 LP FPGA from a .rbf file using Passive Serial (PS)
from a Raspberry Pi Zero 2 W.

Wiring (BCM numbering, defaults):
    Pi GPIO10 (SPI0 MOSI) -> FPGA DATA0
    Pi GPIO11 (SPI0 SCLK) -> FPGA DCLK
    Pi GPIO17             -> FPGA nCONFIG
    Pi GPIO27             <- FPGA nSTATUS   (10k pull-up to VCCIO)
    Pi GPIO22             <- FPGA CONF_DONE (10k pull-up to VCCIO)
    Pi GND                -- FPGA GND
MSEL pins must select PS mode. Config bank VCCIO must be 3.3 V (Pi GPIOs are
3.3 V only). SPI is used for DATA0/DCLK; bytes are bit-reversed because PS
needs LSB first.

Requires: sudo apt install python3-lgpio python3-spidev ; enable SPI
(raspi-config -> Interface Options -> SPI).

Usage: python3 program_fpga.py design.rbf [--speed 20000000]
"""
import argparse
import sys
import time

import lgpio
import spidev

T_CF2CD_S = 0.001         # nCONFIG low time (min 500 ns)
T_CF2ST1_S = 0.001        # settle after nCONFIG high (nSTATUS high within 230 us)
STATUS_TIMEOUT_S = 0.1
DONE_TIMEOUT_S = 0.5
CHUNK = 4096
EXTRA_CLOCK_BYTES = 64    # extra DCLKs for device initialization

# SPI sends MSB first; Passive Serial needs LSB first.
REVERSE = bytes(int(f"{i:08b}"[::-1], 2) for i in range(256))


def wait_for(chip, pin, level, timeout):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        if lgpio.gpio_read(chip, pin) == level:
            return True
        time.sleep(0.0001)
    return lgpio.gpio_read(chip, pin) == level


def program(args):
    with open(args.rbf, "rb") as f:
        data = f.read()
    if not data:
        sys.exit("RBF file is empty")

    chip = lgpio.gpiochip_open(args.gpiochip)
    lgpio.gpio_claim_output(chip, args.nconfig, 1)
    lgpio.gpio_claim_input(chip, args.nstatus)
    lgpio.gpio_claim_input(chip, args.conf_done)

    spi = spidev.SpiDev()
    spi.open(args.spi_bus, args.spi_dev)
    spi.mode = 0  # DCLK idles low, data sampled on rising edge
    spi.max_speed_hz = args.speed

    try:
        # Reset: nCONFIG low, FPGA drives nSTATUS low, then release.
        lgpio.gpio_write(chip, args.nconfig, 0)
        time.sleep(T_CF2CD_S)
        if lgpio.gpio_read(chip, args.nstatus) != 0:
            sys.exit("nSTATUS did not go low after nCONFIG low (check wiring)")
        lgpio.gpio_write(chip, args.nconfig, 1)
        time.sleep(T_CF2ST1_S)
        if not wait_for(chip, args.nstatus, 1, STATUS_TIMEOUT_S):
            sys.exit("nSTATUS did not go high; FPGA not ready")

        start = time.monotonic()
        for i in range(0, len(data), CHUNK):
            spi.writebytes2(data[i:i + CHUNK].translate(REVERSE))
            if lgpio.gpio_read(chip, args.nstatus) == 0:
                sys.exit(f"nSTATUS low near byte {i}: configuration error")
        elapsed = time.monotonic() - start

        spi.writebytes2(bytes(EXTRA_CLOCK_BYTES))
        if not wait_for(chip, args.conf_done, 1, DONE_TIMEOUT_S):
            sys.exit("CONF_DONE stayed low: configuration failed")

        print(f"Configured: {len(data)} bytes in {elapsed:.2f} s")
    finally:
        spi.close()
        for pin in (args.nconfig, args.nstatus, args.conf_done):
            lgpio.gpio_free(chip, pin)
        lgpio.gpiochip_close(chip)


def main():
    p = argparse.ArgumentParser(description="Passive Serial programmer for Cyclone 10 LP")
    p.add_argument("rbf", help="path to .rbf file")
    p.add_argument("--speed", type=int, default=20_000_000, help="DCLK Hz")
    p.add_argument("--nconfig", type=int, default=17, help="BCM pin for nCONFIG")
    p.add_argument("--nstatus", type=int, default=27, help="BCM pin for nSTATUS")
    p.add_argument("--conf-done", dest="conf_done", type=int, default=22, help="BCM pin for CONF_DONE")
    p.add_argument("--gpiochip", type=int, default=0)
    p.add_argument("--spi-bus", type=int, default=0)
    p.add_argument("--spi-dev", type=int, default=0)
    program(p.parse_args())


if __name__ == "__main__":
    main()
