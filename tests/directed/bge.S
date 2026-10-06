// bge.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_BR_TAKEN   ( 2, bge, 0x00000000, 0x00000000)   // equal
  TEST_BR_TAKEN   ( 3, bge, 0x00000001, 0x00000000)
  TEST_BR_TAKEN   ( 4, bge, 0x00000001, 0xffffffff)   // 1 >= -1
  TEST_BR_TAKEN   ( 5, bge, 0xffffffff, 0xfffffffe)
  TEST_BR_TAKEN   ( 6, bge, 0x7fffffff, 0x80000000)
  TEST_BR_TAKEN   ( 7, bge, 0xffffffff, 0xffffffff)
  TEST_BR_NOTTAKEN( 8, bge, 0x00000000, 0x00000001)
  TEST_BR_NOTTAKEN( 9, bge, 0xffffffff, 0x00000001)
  TEST_BR_NOTTAKEN(10, bge, 0xfffffffe, 0xffffffff)
  TEST_BR_NOTTAKEN(11, bge, 0x80000000, 0x7fffffff)
TEST_END
