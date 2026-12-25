// DDR3 test for the Smart Artix DDR3 build (top_smartartix_ddr3): 512 MiB at 0x40000000.
// Needs the bitstream from the synth_smartartix_ddr3 target. UART2, 115200 8N1.
// LED1 = running, LED2 = all tests passed.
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

static uint32_t pattern(uint32_t i) { return i * 0x9E3779B1u ^ 0xA5A5A5A5u; }

static int check(const char *name, uint32_t errors) {
  puts(name);
  puts(errors ? ": FAIL, errors 0x" : ": ok");
  if (errors) puthex(errors);
  putchar('\n');
  return errors != 0;
}

int main(void) {
  set_outputs(GPIO_OUT, 0x1);
  puts("DDR3 test, 512 MiB at 0x40000000\n");

  puts("waiting for DDR3 calibration... ");
  while (!(read_gpio(GPIO_IN) & CALIB_BIT)) {
  }
  puts("done\n");

  int fail = 0;
  uint32_t err;
  const uint32_t words = 64 * 1024 / 4;  // 64 KiB

  // 1. word write/read, with timing
  uint32_t t0 = cycles();
  for (uint32_t i = 0; i < words; i++) DDR[i] = pattern(i);
  uint32_t t1 = cycles();
  err = 0;
  for (uint32_t i = 0; i < words; i++)
    if (DDR[i] != pattern(i)) err++;
  uint32_t t2 = cycles();
  fail |= check("word pattern 64 KiB", err);
  puts("  cycles per write 0x");
  puthex((t1 - t0) / words);
  puts(", per read 0x");
  puthex((t2 - t1) / words);
  putchar('\n');

  // 2. byte and halfword accesses (byte lanes / write masks)
  DDR[0x100] = 0x11223344;
  DDR8[0x400] = 0xAA;
  DDR8[0x403] = 0xBB;
  DDR16[0x201] = 0xCCDD;  // upper half of word 0x100
  err = (DDR[0x100] != 0xCCDD33AA) ? 1 : 0;
  DDR[0x101] = 0x01020304;
  DDR8[0x404 + 2] = 0x7E;
  err += (DDR[0x101] != 0x017E0304);
  err += (DDR8[0x401] != 0x33) + (DDR16[0x200] != 0x33AA);
  fail |= check("byte/halfword", err);

  // 3. one word every 1 MiB over the whole 512 MiB (address decoding, all banks/rows)
  const uint32_t step = 1024 * 1024 / 4;
  const uint32_t n = DDR3_SIZE / 4 / step;
  for (uint32_t i = 0; i < n; i++) DDR[i * step + 5] = pattern(i + 1000);
  err = 0;
  for (uint32_t i = 0; i < n; i++)
    if (DDR[i * step + 5] != pattern(i + 1000)) err++;
  fail |= check("512 MiB sweep", err);

  // 4. last word of the memory
  DDR[DDR3_SIZE / 4 - 1] = 0xDEADBEEF;
  fail |= check("last word", DDR[DDR3_SIZE / 4 - 1] != 0xDEADBEEF);

  puts(fail ? "RESULT: FAIL\n" : "RESULT: PASS\n");
  set_outputs(GPIO_OUT, fail ? 0x1 : 0x2);
  while (1) asm volatile("wfi");
}
