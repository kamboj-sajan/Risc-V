// srli.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RI( 2, srli, 0x80000000, 0x80000000, 0)
  TEST_RI( 3, srli, 0x40000000, 0x80000000, 1)
  TEST_RI( 4, srli, 0x00000001, 0x80000000, 31)
  TEST_RI( 5, srli, 0x0fffffff, 0xffffffff, 4)
  TEST_RI( 6, srli, 0x00123456, 0x12345678, 8)
  TEST_RI( 7, srli, 0x0000000f, 0xf0000000, 28)
TEST_END
