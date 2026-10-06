// sb.S - directed test (expected values computed by hand from the RV32I spec)
#include "test.h"
TEST_BEGIN
  la s0, S0
  la s1, S1
  li t0, 0xaabbccdd
  li a1, 0xffffff11                             // only the low byte is stored
  sw t0, 0(s0); sb a1, 0(s0); lw a2, 0(s0); CHECK( 2, a2, 0xaabbcc11)
  sw t0, 0(s0); sb a1, 1(s0); lw a2, 0(s0); CHECK( 3, a2, 0xaabb11dd)
  sw t0, 0(s0); sb a1, 2(s0); lw a2, 0(s0); CHECK( 4, a2, 0xaa11ccdd)
  sw t0, 0(s0); sb a1, 3(s0); lw a2, 0(s0); CHECK( 5, a2, 0x11bbccdd)
  lbu a2, 3(s0); CHECK(6, a2, 0x11)
  sw t0, 0(s0); sb a1, -1(s1); lw a2, 0(s0); CHECK( 7, a2, 0x11bbccdd)  // negative offset
  sw t0, 0(s0); sb x0, 2(s0);  lw a2, 0(s0); CHECK( 8, a2, 0xaa00ccdd)  // store x0
  sw zero, 0(s1); li a3, 0x80
  sb a3, 0(s1); sb a3, 1(s1); sb a3, 2(s1); sb a3, 3(s1)
  lw a2, 0(s1); CHECK( 9, a2, 0x80808080)
  lb a2, 2(s1); CHECK(10, a2, 0xffffff80)
  lw a2, 4(s1); CHECK(11, a2, 0x5a5a5a5a)     // guard untouched
  j pass

  .data
  .align 4
S0: .word 0
S1: .word 0
S2: .word 0x5a5a5a5a     // guard word, must never change
  .text
TEST_END
