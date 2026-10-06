// nopad_alu.S - every ALU instruction, NOP-padded, no hazards possible.
#include "nopad.h"
NOPAD_BEGIN
  LI(a0, 0x12345678)
  LI(a1, 0x80000003)
  add  a2, a0, a1;  sub  a3, a0, a1;  sll a4, a0, a1;  slt a5, a0, a1;  P
  sltu a6, a0, a1;  xor  a7, a0, a1;  srl s2, a1, a0;  sra s3, a1, a0;  P
  or   s4, a0, a1;  and  s5, a0, a1;  P
  addi s6, a2, -1;  slti s7, a1, 5;  sltiu s8, a1, 5;  xori s9, a0, -1;  P
  ori  s10, a0, 0x0f0;  andi s11, a1, 0x7ff;  slli t3, a0, 4;  srli t4, a1, 4;  P
  srai t5, a1, 4;   add  t6, a2, a3;  P
  add  a2, t6, s11;  P
  sub  a3, a2, t5;  P
NOPAD_END
