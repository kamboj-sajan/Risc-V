// fibonacci.c - iterative fib(0..30) table plus recursive fib(18), checked
// against the known sequence.
#include "runtime.h"

static const unsigned int known[31] = {
    0, 1, 1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987, 1597, 2584,
    4181, 6765, 10946, 17711, 28657, 46368, 75025, 121393, 196418, 317811, 514229, 832040};
unsigned int table[31];
volatile int rec_n = 18;

__attribute__((noinline)) static unsigned int fib_rec(int n) {
  return n < 2 ? (unsigned int)n : fib_rec(n - 1) + fib_rec(n - 2);
}

int main(void) {
  table[0] = 0;
  table[1] = 1;
  for (int i = 2; i < 31; i++) table[i] = table[i - 1] + table[i - 2];
  for (int i = 0; i < 31; i++) CHECK(i + 1, table[i] == known[i]);
  CHECK(50, fib_rec(rec_n) == 2584);
  return 0;
}
