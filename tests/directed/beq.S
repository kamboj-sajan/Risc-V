// beq.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_BR_TAKEN   ( 2, beq, 0x00000000, 0x00000000)
  TEST_BR_TAKEN   ( 3, beq, 0x00000001, 0x00000001)
  TEST_BR_TAKEN   ( 4, beq, 0xffffffff, 0xffffffff)
  TEST_BR_TAKEN   ( 5, beq, 0x80000000, 0x80000000)
  TEST_BR_NOTTAKEN( 6, beq, 0x00000000, 0x00000001)
  TEST_BR_NOTTAKEN( 7, beq, 0x00000001, 0x00000000)
  TEST_BR_NOTTAKEN( 8, beq, 0xffffffff, 0x00000001)
  TEST_BR_NOTTAKEN( 9, beq, 0x7fffffff, 0xffffffff)
  // backward taken branch (loop)
  li a3, 0; li a4, 5
1: addi a3, a3, 1
  beq a3, a4, 2f
  j 1b
2: CHECK(10, a3, 5)
TEST_END
