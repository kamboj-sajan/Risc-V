// bgeu.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_BR_TAKEN   ( 2, bgeu, 0x00000000, 0x00000000)
  TEST_BR_TAKEN   ( 3, bgeu, 0x00000001, 0x00000000)
  TEST_BR_TAKEN   ( 4, bgeu, 0xffffffff, 0x00000001)  // signed would be not-taken
  TEST_BR_TAKEN   ( 5, bgeu, 0x80000000, 0x7fffffff)
  TEST_BR_TAKEN   ( 6, bgeu, 0xffffffff, 0xfffffffe)
  TEST_BR_NOTTAKEN( 7, bgeu, 0x00000000, 0x00000001)
  TEST_BR_NOTTAKEN( 8, bgeu, 0x00000001, 0xffffffff)
  TEST_BR_NOTTAKEN( 9, bgeu, 0x7fffffff, 0x80000000)
TEST_END
