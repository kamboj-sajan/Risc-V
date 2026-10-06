// nopad.h - helpers for NOP-padded, branch-free tests (phase-3 sanity check
// of the bare pipeline with forwarding, stalls and flushes disabled).
// Two NOPs between a producer and its consumer are enough because the
// register file writes through (WB and ID share a cycle).  There are no
// branches/jumps, so correctness is judged only by the commit-log diff
// against the ISS; the test always ends by writing 1 to tohost.
#ifndef TOHOST
#define TOHOST 0x10000
#endif
#define P   nop; nop;
// li/la expand to lui+addi on the same register (a back-to-back RAW hazard),
// so large constants and addresses are built with padding in between.
#define LI(r, v) lui r, %hi(v); P addi r, r, %lo(v); P
#define LA(r, s) lui r, %hi(s); P addi r, r, %lo(s); P
#define NOPAD_BEGIN .section .text.init; .globl _start; _start:
#define NOPAD_END   li t0, 1; P li t1, TOHOST; P sw t0, 0(t1); P nop; nop; nop; nop;
