// DDR3 test for the Smart Artix DDR3 build (top_smartartix_ddr3): 512 MiB at 0x40000000.
// Needs the bitstream from the synth_smartartix_ddr3 target. UART2, 115200 8N1.
// Press KEY1 to run the full test: every word of the 512 MiB is written, then read back.
// LEDs: after DDR3 calibration both blink 3x, then they alternate while waiting for KEY1.
// KEY1: LED2 blinks 2x, then the test runs (LED2 on, LED1 toggles once per 1 MiB step),
// then both blink 2x and the alternating idle pattern resumes. The result is on the UART.
#include <stdint.h>

#include "demo_system.h"
#include "gpio.h"

#define DDR ((volatile uint32_t *)DDR3_BASE)
#define DDR8 ((volatile uint8_t *)DDR3_BASE)
#define DDR16 ((volatile uint16_t *)DDR3_BASE)
#define CALIB_BIT 0x4  // gp_i[2] = MIG init_calib_complete

static inline uint32_t cycles(void) {
  uint32_t c;
  asm volatile("csrr %0, mcycle" : "=r"(c));
  return c;
}

#define CPU_HZ 50000000u
#define MIB_WORDS (1024 * 1024 / 4)
#define MIBS (DDR3_SIZE / (1024 * 1024))

// the pattern changes every run, so data left over from the previous run cannot pass
static uint32_t seed;
static uint32_t pattern(uint32_t i) { return (i * 0x9E3779B1u) ^ seed; }

static void report(const char *name, uint32_t errors) {
  puts(name);
  if (errors) {
    puts(": FAIL, errors 0x");
    puthex(errors);
  } else {
    puts(": ok");
  }
  putchar('\n');
}

// accumulates cycle deltas into seconds so the 32-bit mcycle wrap does not matter
typedef struct {
  uint32_t secs, acc;
} timer_t_;

static void timer_add(timer_t_ *t, uint32_t delta) {
  t->acc += delta;
  while (t->acc >= CPU_HZ) {
    t->acc -= CPU_HZ;
    t->secs++;
  }
}

#define KEY_PRESSED() (read_gpio(GPIO_IN_DBNC) & 0x1)

static void delay_ms(uint32_t ms) {
  uint32_t t0 = cycles();
  while ((cycles() - t0) < ms * (CPU_HZ / 1000)) {
  }
}

static void blink_both(int n) {
  for (int i = 0; i < n; i++) {
    set_outputs(GPIO_OUT, 0x3);
    delay_ms(200);
    set_outputs(GPIO_OUT, 0x0);
    delay_ms(200);
  }
}

static void blink_led2(int n) {
  for (int i = 0; i < n; i++) {
    set_outputs(GPIO_OUT, 0x2);
    delay_ms(200);
    set_outputs(GPIO_OUT, 0x0);
    delay_ms(200);
  }
}

// Alternates LED1/LED2 until KEY1 is pressed.
static void idle_until_key(void) {
  while (KEY_PRESSED()) {  // ignore a key still held from before
  }
  uint32_t leds = 0x1;
  for (;;) {
    set_outputs(GPIO_OUT, leds);
    uint32_t t0 = cycles();
    while ((cycles() - t0) < 300 * (CPU_HZ / 1000)) {
      if (KEY_PRESSED()) return;
    }
    leds ^= 0x3;
  }
}

// LED2 stays on, LED1 toggles once per 1 MiB step
static uint32_t led1;
static void step_led(void) {
  led1 ^= 0x1;
  set_outputs(GPIO_OUT, 0x2 | led1);
}

static uint32_t small_tests(void) {
  uint32_t err = 0;
  DDR[0x100] = 0x11223344;
  DDR8[0x400] = 0xAA;
  DDR8[0x403] = 0xBB;
  DDR16[0x201] = 0xCCDD;
  err += (DDR[0x100] != 0xCCDD33AA);
  DDR[0x101] = 0x01020304;
  DDR8[0x404 + 2] = 0x7E;
  err += (DDR[0x101] != 0x017E0304);
  err += (DDR8[0x401] != 0x33) + (DDR16[0x200] != 0x33AA);
  return err;
}

// Writes then reads the whole memory in 1 MiB steps; returns the number of bad words.
static uint32_t full_test(void) {
  timer_t_ tw = {0, 0}, tr = {0, 0};
  uint32_t errors = 0, shown = 0;

  for (uint32_t m = 0; m < MIBS; m++) {
    volatile uint32_t *p = DDR + (uint32_t)m * MIB_WORDS;
    uint32_t base = m * MIB_WORDS;
    uint32_t t0 = cycles();
    for (uint32_t i = 0; i < MIB_WORDS; i++) p[i] = pattern(base + i);
    timer_add(&tw, cycles() - t0);
    puts("write MiB 0x");
    puthex(m);
    puts(" @0x");
    puthex(DDR3_BASE + m * 1024 * 1024);
    puts(" done\n");
    step_led();
  }
  puts("write phase done\n");
  for (uint32_t m = 0; m < MIBS; m++) {
    volatile uint32_t *p = DDR + (uint32_t)m * MIB_WORDS;
    uint32_t base = m * MIB_WORDS;
    uint32_t t0 = cycles();
    uint32_t block_err = 0;
    for (uint32_t i = 0; i < MIB_WORDS; i++) {
      uint32_t v = p[i];
      if (v != pattern(base + i)) {
        errors++;
        block_err++;
        if (shown < 4) {  // first few bad words
          shown++;
          puts("  bad @0x");
          puthex(DDR3_BASE + (base + i) * 4);
          puts(" got 0x");
          puthex(v);
          puts(" want 0x");
          puthex(pattern(base + i));
          putchar('\n');
        }
      }
    }
    timer_add(&tr, cycles() - t0);
    puts("read  MiB 0x");
    puthex(m);
    puts(block_err ? " FAIL, bad words 0x" : " ok");
    if (block_err) puthex(block_err);
    putchar('\n');
    step_led();
  }
  puts("  write time 0x");
  puthex(tw.secs);
  puts(" s, read time 0x");
  puthex(tr.secs);
  puts(" s\n");
  return errors;
}

int main(void) {
  puts("DDR3 test, 512 MiB at 0x40000000\n");
  set_outputs(GPIO_OUT, 0x1);

  puts("waiting for DDR3 calibration... ");
  while (!(read_gpio(GPIO_IN) & CALIB_BIT)) {
  }
  puts("done\n");
  blink_both(3);

  for (uint32_t run = 1;; run++) {
    puts("\nPress KEY1 to run the full 512 MiB test\n");
    idle_until_key();
    blink_led2(2);

    seed = run * 0x01010101u ^ 0xA5A5A5A5u;
    led1 = 0;
    set_outputs(GPIO_OUT, 0x2);
    puts("run 0x");
    puthex(run);
    putchar('\n');

    uint32_t fail = 0, err;
    err = small_tests();
    report("byte/halfword", err);
    fail |= err;
    err = full_test();
    report("full 512 MiB", err);
    fail |= err;

    puts(fail ? "RESULT: FAIL\n" : "RESULT: PASS\n");
    blink_both(2);
  }
}
