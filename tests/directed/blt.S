// blt.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_BR_TAKEN   ( 2, blt, 0x00000000, 0x00000001)
  TEST_BR_TAKEN   ( 3, blt, 0xffffffff, 0x00000001)   // -1 < 1
  TEST_BR_TAKEN   ( 4, blt, 0xfffffffe, 0xffffffff)   // -2 < -1
  TEST_BR_TAKEN   ( 5, blt, 0x80000000, 0x7fffffff)   // INT_MIN < INT_MAX
  TEST_BR_TAKEN   ( 6, blt, 0x80000000, 0x00000000)
  TEST_BR_NOTTAKEN( 7, blt, 0x00000001, 0x00000000)
  TEST_BR_NOTTAKEN( 8, blt, 0x00000001, 0xffffffff)   // signed: 1 > -1
  TEST_BR_NOTTAKEN( 9, blt, 0xffffffff, 0xfffffffe)
  TEST_BR_NOTTAKEN(10, blt, 0x7fffffff, 0x80000000)
  TEST_BR_NOTTAKEN(11, blt, 0x00000005, 0x00000005)   // equal: not less
  TEST_BR_NOTTAKEN(12, blt, 0xffffffff, 0xffffffff)
TEST_END
