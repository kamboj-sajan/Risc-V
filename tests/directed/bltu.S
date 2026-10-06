// bltu.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_BR_TAKEN   ( 2, bltu, 0x00000000, 0x00000001)
  TEST_BR_TAKEN   ( 3, bltu, 0x00000001, 0xffffffff)  // unsigned: 1 < max
  TEST_BR_TAKEN   ( 4, bltu, 0x7fffffff, 0x80000000)
  TEST_BR_TAKEN   ( 5, bltu, 0xfffffffe, 0xffffffff)
  TEST_BR_NOTTAKEN( 6, bltu, 0x00000001, 0x00000000)
  TEST_BR_NOTTAKEN( 7, bltu, 0xffffffff, 0x00000001)  // signed would be taken
  TEST_BR_NOTTAKEN( 8, bltu, 0x80000000, 0x7fffffff)
  TEST_BR_NOTTAKEN( 9, bltu, 0x00000005, 0x00000005)
  TEST_BR_NOTTAKEN(10, bltu, 0xffffffff, 0xffffffff)
TEST_END
