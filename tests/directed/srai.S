// srai.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RI( 2, srai, 0x80000000, 0x80000000, 0)
  TEST_RI( 3, srai, 0xc0000000, 0x80000000, 1)
  TEST_RI( 4, srai, 0xffffffff, 0x80000000, 31)
  TEST_RI( 5, srai, 0x3fffffff, 0x7fffffff, 1)
  TEST_RI( 6, srai, 0xfffffffc, 0xfffffff0, 2)
  TEST_RI( 7, srai, 0xf8123456, 0x81234567, 4)
  TEST_RI( 8, srai, 0x00000000, 0x7fffffff, 31)
  TEST_RI( 9, srai, 0xffffffff, 0xf0000000, 28)
  // SRAI vs SRLI differ only in imm[10]: same operand, both encodings
  TEST_RI(10, srli, 0x0f000000, 0xf0000000, 4)
  TEST_RI(11, srai, 0xff000000, 0xf0000000, 4)
TEST_END
