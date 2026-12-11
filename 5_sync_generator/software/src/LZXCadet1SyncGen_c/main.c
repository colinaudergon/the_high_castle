/*
 * LZX Cadet 1 sync generator, ATmega88A.
 * C port of ../LZXCadet1SyncGen/main.asm.
 * Original firmware: Ed Leckie, revisions by Lars Larsen, LZX Industries.
 */

#ifndef F_CPU
#define F_CPU 13500000UL
#endif

#ifndef ENABLE_HORIZONTAL_PHASE_BUTTONS
#define ENABLE_HORIZONTAL_PHASE_BUTTONS 0
#endif

#if ENABLE_HORIZONTAL_PHASE_BUTTONS && F_CPU != 13500000UL
#error "Horizontal phase buttons require a 13.5 MHz clock"
#endif

#include <avr/interrupt.h>
#include <avr/io.h>
#include <avr/sleep.h>
#include <stdbool.h>
#include <stdint.h>

#define HORIZONTAL_SYNC_PIN PB1
#define COMPOSITE_SYNC_PIN PB2
#define CLOCK_DIVIDE_BY_FOUR_PIN PB3
#define INVERTED_FIELD_PIN PB0
#if ENABLE_HORIZONTAL_PHASE_BUTTONS
#define COLOUR_BAR_PINS _BV(PC3)
#define SHORTEN_LINE_BUTTON_PIN PC4
#define LENGTHEN_LINE_BUTTON_PIN PC5
#define HORIZONTAL_PHASE_BUTTON_PINS (_BV(SHORTEN_LINE_BUTTON_PIN) | _BV(LENGTHEN_LINE_BUTTON_PIN))
#define BUTTON_DEBOUNCE_SAMPLES 156
#else
#define COLOUR_BAR_PINS (_BV(PC3) | _BV(PC4) | _BV(PC5))
#endif
#define GENLOCK_ENABLE_PIN PD0
#define GENLOCK_LED_PIN PD1
#define EXTERNAL_VERTICAL_SYNC_PIN PD2
#define BURST_GATE_PIN PD3
#define EXTERNAL_FIELD_PIN PD4
#define BLANKING_PIN PD5
#define FIELD_PIN PD6
#define VERTICAL_SYNC_PIN PD7

#define TIMER1_PWM_OUTPUTS (_BV(COM1A1) | _BV(COM1B1) | _BV(WGM11))

enum FrameState {
    FIELD_2_POST_ACTIVE = 1,
    FIELD_2_ACTIVE,
    FIELD_2_PRE_ACTIVE,
    FIELD_2_POST_EQUALIZING,
    FIELD_2_VERTICAL_SYNC,
    FIELD_2_PRE_EQUALIZING,
    FIELD_1_POST_ACTIVE,
    FIELD_1_ACTIVE,
    FIELD_1_PRE_ACTIVE,
    FIELD_1_POST_EQUALIZING,
    FIELD_1_VERTICAL_SYNC,
    FIELD_1_PRE_EQUALIZING
};

/* Equalizing and vertical-sync counts are half-lines; video counts are lines. */
struct VideoTiming {
    uint16_t fullLineTop;
    uint16_t halfLineTop;
    uint16_t longSyncWidth;
    uint8_t shortSyncWidth;
    uint8_t normalSyncWidth;
    uint8_t blankingWidth;
    uint16_t stateLineCounts[FIELD_1_PRE_EQUALIZING + 1];
};

static struct VideoTiming videoTiming;
static uint8_t genlockMissedFrames;
static uint8_t frameState;
static uint16_t remainingLines;
static uint16_t nextLineTop;
static volatile bool halfLineSyncEnabled;
static volatile bool secondHalfLine;

#if ENABLE_HORIZONTAL_PHASE_BUTTONS
static uint8_t lastButtonSample;
static uint8_t stableButtonState;
static uint8_t buttonDebounceSamples;

static inline uint16_t horizontal_phase_line_top(void)
{
    uint8_t buttonSample = (uint8_t)~PINC & HORIZONTAL_PHASE_BUTTON_PINS;

    if (buttonSample != lastButtonSample) {
        lastButtonSample = buttonSample;
        buttonDebounceSamples = 0;
    } else if (buttonDebounceSamples < BUTTON_DEBOUNCE_SAMPLES) {
        if (++buttonDebounceSamples == BUTTON_DEBOUNCE_SAMPLES) {
            stableButtonState = buttonSample;
        }
    }

    if (nextLineTop == videoTiming.fullLineTop) {
        if (stableButtonState == _BV(SHORTEN_LINE_BUTTON_PIN)) {
            return nextLineTop - 1;
        }
        if (stableButtonState == _BV(LENGTHEN_LINE_BUTTON_PIN)) {
            return nextLineTop + 1;
        }
    }
    return nextLineTop;
}
#endif

/* Set up the outputs and duration for the next part of the interlaced frame. */
static inline void enter_frame_state(uint8_t nextState)
{
    frameState = nextState;
    remainingLines = videoTiming.stateLineCounts[nextState];

    switch (nextState) {
    case FIELD_1_PRE_EQUALIZING:
        /* Begin field 1's short pulses with vertical sync deasserted. */
        PORTD &= (uint8_t)~_BV(VERTICAL_SYNC_PIN);
        /* Fall through. */
    case FIELD_2_PRE_EQUALIZING:
        /* Both fields enter half-line timing before the broad sync pulses. */
        nextLineTop = videoTiming.halfLineTop;
        halfLineSyncEnabled = true;
        secondHalfLine = true;
        OCR1B = videoTiming.shortSyncWidth;
        break;

    case FIELD_1_VERTICAL_SYNC:
        /* Broad pulses identify vertical sync; update both field outputs. */
        OCR1B = videoTiming.longSyncWidth;
        PORTB |= _BV(INVERTED_FIELD_PIN);
        PORTD &= (uint8_t)~_BV(FIELD_PIN);
        PORTD |= _BV(VERTICAL_SYNC_PIN);
        genlockMissedFrames = (genlockMissedFrames + 1) & 0x0f;
        /* Blink the indicator when no external edge has reset the counter. */
        PORTD |= _BV(GENLOCK_LED_PIN);
        if (genlockMissedFrames & _BV(3)) {
            PORTD &= (uint8_t)~_BV(GENLOCK_LED_PIN);
        }
        break;

    case FIELD_2_VERTICAL_SYNC:
        /* Field 2 uses the opposite field polarity and the same broad pulse. */
        OCR1B = videoTiming.longSyncWidth;
        PORTB &= (uint8_t)~_BV(INVERTED_FIELD_PIN);
        PORTD |= _BV(FIELD_PIN) | _BV(VERTICAL_SYNC_PIN);
        break;

    case FIELD_2_POST_EQUALIZING:
        PORTD |= _BV(VERTICAL_SYNC_PIN);
        /* Fall through. */
    case FIELD_1_POST_EQUALIZING:
        /* Return to short pulses for the remaining half-line interval. */
        OCR1B = videoTiming.shortSyncWidth;
        break;

    case FIELD_1_PRE_ACTIVE:
    case FIELD_2_PRE_ACTIVE:
        /* Restore normal sync and full-line timing before active video. */
        OCR1B = videoTiming.normalSyncWidth;
        OCR1A = videoTiming.normalSyncWidth;
        PORTD &= (uint8_t)~_BV(VERTICAL_SYNC_PIN);
        nextLineTop = videoTiming.fullLineTop;
        halfLineSyncEnabled = false;
        secondHalfLine = false;
        break;

    case FIELD_1_ACTIVE:
    case FIELD_2_ACTIVE:
        /* Enable the per-line blanking pulse during the active region. */
        OCR0B = videoTiming.blankingWidth;
        break;

    case FIELD_1_POST_ACTIVE:
    case FIELD_2_POST_ACTIVE:
        /* A compare value beyond Timer0's TOP disables that pulse. */
        OCR0B = UINT8_MAX;
        break;
    }
}

ISR(TIMER1_COMPA_vect)
{
    /* Gate HSYNC on alternate half-lines during equalizing and vertical sync. */
    if (halfLineSyncEnabled) {
        if (secondHalfLine) {
            TCCR1A = TIMER1_PWM_OUTPUTS;
            secondHalfLine = false;
        } else {
            PORTB &= (uint8_t)~_BV(HORIZONTAL_SYNC_PIN);
            TCCR1A = _BV(COM1B1) | _BV(WGM11);
            secondHalfLine = true;
        }
    } else {
        TCCR1A = TIMER1_PWM_OUTPUTS;
    }
}

ISR(TIMER1_OVF_vect)
{
    /*
     * Unlike the assembly's fixed reload, follow Timer1's elapsed cycles so
     * the C ISR prologue does not move blanking by its full execution time.
     * The offset includes the calculation/write delay at -Os; see README.
     */
    TCNT0 = (uint8_t)(TCNT1 >> 3) + 6;
    PORTC &= (uint8_t)~COLOUR_BAR_PINS;
    /* State transitions select the TOP to be applied on the next overflow. */
#if ENABLE_HORIZONTAL_PHASE_BUTTONS
    ICR1 = horizontal_phase_line_top();
#else
    ICR1 = nextLineTop;
#endif

    if (!(PIND & _BV(GENLOCK_ENABLE_PIN))) {
        PORTD &= (uint8_t)~_BV(GENLOCK_LED_PIN);
        genlockMissedFrames = 0;
    } else if (EIFR & _BV(INTF0)) {
        /* INT0 is polled, not enabled: an ISR would consume this flag. */
        EIFR = _BV(INTF0);
        PORTD |= _BV(GENLOCK_LED_PIN);
        genlockMissedFrames = 0;

        /* Only an odd-field edge in an eligible half-line phase resynchronizes. */
        if ((!halfLineSyncEnabled || secondHalfLine) && (PIND & _BV(EXTERNAL_FIELD_PIN))) {
            /* Resume directly at field 1's pre-active region. */
            enter_frame_state(FIELD_1_PRE_ACTIVE);
            return;
        }
    }

    if (--remainingLines == 0) {
        enter_frame_state(
            frameState == FIELD_2_POST_ACTIVE ? FIELD_1_PRE_EQUALIZING : frameState - 1);
    }
}

static void configure_video_timing(void)
{
    videoTiming = (struct VideoTiming){
        .fullLineTop = F_CPU / 15625UL - 1,
        .halfLineTop = (F_CPU / 15625UL - 1) / 2,
        .longSyncWidth = F_CPU * 27UL / 1000000UL,
        .shortSyncWidth = F_CPU * 22UL / 10000000UL,
        .normalSyncWidth = F_CPU * 44UL / 10000000UL,
        .blankingWidth = (F_CPU * 12UL / 1000000UL) >> 3,
        .stateLineCounts = {
            [FIELD_1_PRE_EQUALIZING] = 6,
            [FIELD_1_VERTICAL_SYNC] = 5,
            [FIELD_1_POST_EQUALIZING] = 5,
            [FIELD_1_PRE_ACTIVE] = 22,
            [FIELD_1_ACTIVE] = 280,
            [FIELD_1_POST_ACTIVE] = 3,
            [FIELD_2_PRE_EQUALIZING] = 5,
            [FIELD_2_VERTICAL_SYNC] = 5,
            [FIELD_2_POST_EQUALIZING] = 4,
            [FIELD_2_PRE_ACTIVE] = 22,
            [FIELD_2_ACTIVE] = 280,
            [FIELD_2_POST_ACTIVE] = 3,
        },
    };
}

static void initialize_video(void)
{

/*
* DDRB, DDRC, DDRD: configure the selected pins as outputs—sync, field flags, blanking, clock/4, LED, burst gate and legacy colour-bar pins.
* With phase buttons enabled, PC4 and PC5 are inputs instead.
* PORTB &= ...: initially drives HSYNC’s output latch low.
* PORTC &= ...: drives the colour-bar pins low.
* PORTD |= ...: initially sets the genlock LED pin high.
*/

    DDRB |= _BV(INVERTED_FIELD_PIN) | _BV(HORIZONTAL_SYNC_PIN) | _BV(COMPOSITE_SYNC_PIN)
        | _BV(CLOCK_DIVIDE_BY_FOUR_PIN);
    DDRC |= COLOUR_BAR_PINS;
    DDRD |= _BV(GENLOCK_LED_PIN) | _BV(BURST_GATE_PIN) | _BV(BLANKING_PIN) | _BV(FIELD_PIN)
        | _BV(VERTICAL_SYNC_PIN);
    PORTB &= (uint8_t)~_BV(HORIZONTAL_SYNC_PIN);
    PORTC &= (uint8_t)~COLOUR_BAR_PINS;
    PORTD |= _BV(GENLOCK_LED_PIN);

#if ENABLE_HORIZONTAL_PHASE_BUTTONS
    DDRC &= (uint8_t)~HORIZONTAL_PHASE_BUTTON_PINS;
    PORTC |= HORIZONTAL_PHASE_BUTTON_PINS;
#endif

    configure_video_timing();

    /* Configure stopped timers, then release them together. */
    GTCCR = _BV(TSM) | _BV(PSRASY) | _BV(PSRSYNC);
    TCCR1A = TIMER1_PWM_OUTPUTS | _BV(COM1A0);
    TCCR1B = _BV(WGM13) | _BV(WGM12) | _BV(CS10);
    TCCR0A = _BV(COM0B1) | _BV(WGM01) | _BV(WGM00);
    TCCR0B = _BV(WGM02) | _BV(CS01);
    TCCR2A = _BV(COM2A0) | _BV(WGM21) | _BV(WGM20);
    TCCR2B = _BV(WGM22) | _BV(CS20);
    OCR2A = 1;
    TCNT2 = 0;

    OCR0A = videoTiming.fullLineTop >> 3;
    OCR0B = videoTiming.blankingWidth;
    ICR1 = videoTiming.halfLineTop;
    nextLineTop = videoTiming.halfLineTop;
    OCR1B = videoTiming.longSyncWidth;
    OCR1A = (uint8_t)(F_CPU * 12UL / 1000000UL);
    frameState = FIELD_1_VERTICAL_SYNC;
    remainingLines = videoTiming.stateLineCounts[FIELD_1_VERTICAL_SYNC];
    TCNT1 = 0;
    TCNT0 = 0x45;

    EIMSK = 0;
    /* Latch INT0 rising edges for polling without enabling its interrupt. */
    EICRA = _BV(ISC01) | _BV(ISC00);
    TIMSK0 = 0;
    TIMSK2 = 0;
    TIFR1 = _BV(TOV1) | _BV(OCF1A) | _BV(OCF1B) | _BV(ICF1);
    TIMSK1 = _BV(TOIE1) | _BV(OCIE1A);
    GTCCR = 0;
}

int main(void)
{
    initialize_video();
    set_sleep_mode(SLEEP_MODE_IDLE);
    sleep_enable();
    sei();

    for (;;) {
        sleep_cpu();
    }
}
