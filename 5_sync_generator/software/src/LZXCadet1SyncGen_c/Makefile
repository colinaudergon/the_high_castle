MCU ?= atmega88a
F_CPU ?= 13500000UL
ENABLE_HORIZONTAL_PHASE_BUTTONS ?= 0
AVR_PREFIX ?= avr-

CC = $(AVR_PREFIX)gcc
OBJCOPY = $(AVR_PREFIX)objcopy
OBJDUMP = $(AVR_PREFIX)objdump
SIZE = $(AVR_PREFIX)size
CPPFLAGS += -DF_CPU=$(F_CPU) -DENABLE_HORIZONTAL_PHASE_BUTTONS=$(ENABLE_HORIZONTAL_PHASE_BUTTONS)
CFLAGS += -mmcu=$(MCU) -std=c11 -Os -Wall -Wextra -Werror \
          -ffunction-sections -fdata-sections
LDFLAGS += -mmcu=$(MCU) -Wl,--gc-sections

.PHONY: all clean main.lss
all: build/main.hex

build:
	mkdir -p $@

build/main.elf: main.c Makefile | build
	$(CC) $(CPPFLAGS) $(CFLAGS) $(LDFLAGS) -o $@ $<
	$(SIZE) $@

build/main.hex: build/main.elf
	$(OBJCOPY) -O ihex -R .eeprom $< $@

main.lss: build/main.lss

build/main.lss: build/main.elf
	$(OBJDUMP) -d -S $< > $@

clean:
	$(RM) build/main.elf build/main.hex build/main.lss
