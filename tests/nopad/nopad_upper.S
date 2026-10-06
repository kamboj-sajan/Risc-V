// nopad_upper.S - LUI / AUIPC / FENCE / SYSTEM no-ops, NOP-padded.
#include "nopad.h"
NOPAD_BEGIN
  lui a0, 0xfffff;  auipc a1, 0;  auipc a2, 0x80000;  lui a3, 0x1;  P
  addi a0, a0, 0x7ff;  add a4, a1, a2;  fence;  ecall;  ebreak;  P
  sub a5, a4, a3;  P
NOPAD_END
