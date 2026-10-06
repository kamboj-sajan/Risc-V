// nopad_mem.S - loads/stores of every width, NOP-padded.
#include "nopad.h"
NOPAD_BEGIN
  LA(s0, buf)
  LI(a0, 0xa5b6c7d8)
  sw a0, 0(s0);  sh a0, 6(s0);  sb a0, 9(s0);  sb a0, 11(s0);  P
  lw a1, 0(s0);  lh a2, 0(s0);  lhu a3, 2(s0);  lb a4, 3(s0);  lbu a5, 1(s0);  P
  lw a6, 4(s0);  lw a7, 8(s0);  lh s2, 6(s0);  lbu s3, 9(s0);  P
  add s4, a1, a6;  P
  sw s4, 12(s0);  P
  lw s5, 12(s0);  P
  sub s6, s5, a1;  P
NOPAD_END
  .data
  .align 4
buf: .word 0x11111111, 0x22222222, 0x33333333, 0x44444444
