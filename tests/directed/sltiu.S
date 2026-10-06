// sltiu.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  TEST_RI( 2, sltiu, 1, 0x00000000, 1)                   // seqz idiom
  TEST_RI( 3, sltiu, 0, 0x00000005, 1)
  TEST_RI( 4, sltiu, 0, 0x00000000, 0)
  TEST_RI( 5, sltiu, 1, 0x00000000, -1)                  // imm sign-extends to 0xffffffff
  TEST_RI( 6, sltiu, 0, 0xffffffff, -1)
  TEST_RI( 7, sltiu, 1, 0xfffffffe, -1)
  TEST_RI( 8, sltiu, 0, 0x00000800, 2047)
  TEST_RI( 9, sltiu, 1, 0x000007fe, 2047)
  TEST_RI(10, sltiu, 1, 0x7fffffff, -2048)               // vs 0xfffff800 unsigned
TEST_END
