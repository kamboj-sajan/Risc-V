// bne.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_BR_TAKEN   ( 2, bne, 0x00000000, 0x00000001)
  TEST_BR_TAKEN   ( 3, bne, 0x00000001, 0x00000000)
  TEST_BR_TAKEN   ( 4, bne, 0xffffffff, 0x00000001)
  TEST_BR_TAKEN   ( 5, bne, 0x80000000, 0x00000000)
  TEST_BR_NOTTAKEN( 6, bne, 0x00000000, 0x00000000)
  TEST_BR_NOTTAKEN( 7, bne, 0xffffffff, 0xffffffff)
  TEST_BR_NOTTAKEN( 8, bne, 0x80000000, 0x80000000)
  li a3, 0; li a4, 7               // backward loop
1: addi a3, a3, 1
  bne a3, a4, 1b
  CHECK(9, a3, 7)
TEST_END
