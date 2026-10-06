// addi.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RI( 2, addi, 0x00000000, 0x00000000, 0)
  TEST_RI( 3, addi, 0x00000002, 0x00000001, 1)
  TEST_RI( 4, addi, 0x0000000a, 0x00000003, 7)
  TEST_RI( 5, addi, 0xffffffff, 0x00000000, -1)          // negative immediate
  TEST_RI( 6, addi, 0xffffffff, 0x00000005, -6)
  TEST_RI( 7, addi, 0x80000000, 0x7fffffff, 1)
  TEST_RI( 8, addi, 0x000007ff, 0x00000000, 2047)        // max immediate
  TEST_RI( 9, addi, 0xfffff800, 0x00000000, -2048)       // min immediate
  TEST_RI(10, addi, 0x7fffffff, 0x80000000, -1)
TEST_END
