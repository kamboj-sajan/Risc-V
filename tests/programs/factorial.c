// factorial.c - recursive factorial 1..12 (uses __mulsi3), plus signed and
// unsigned division / remainder corner cases (uses __divsi3 etc.).
#include "runtime.h"

static const unsigned int fact_known[13] = {
    1, 1, 2, 6, 24, 120, 720, 5040, 40320, 362880, 3628800, 39916800, 479001600};
volatile int vn = 12;
volatile int va = -100, vb = 7, vc = 100, vd = -7, vz = 0;
volatile unsigned int vu = 0xffffffffu, vten = 10;

__attribute__((noinline)) static unsigned int fact(unsigned int n) {
  return n <= 1 ? 1u : n * fact(n - 1);
}

int main(void) {
  for (int i = 0; i <= vn; i++) CHECK(i + 1, fact(i) == fact_known[i]);
  CHECK(20, fact(12) / fact(10) == 132u);
  CHECK(21, va / vb == -14);
  CHECK(22, va % vb == -2);
  CHECK(23, vc / vd == -14);
  CHECK(24, vc % vd == 2);
  CHECK(25, va / vd == 14);
  CHECK(26, vu / vten == 429496729u);
  CHECK(27, vu % vten == 5u);
  CHECK(28, vc / vz == -1);                 // RISC-V divide-by-zero convention
  CHECK(29, vc % vz == 100);
  CHECK(30, (-vn) * vb == -84);
  return 0;
}
