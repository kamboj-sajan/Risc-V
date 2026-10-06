// crt0.S - C runtime start-up for the bare-metal test programs.
//   * sp = 0x0000_FFF0 (top of RAM, 16-byte aligned)
//   * zero .bss
//   * call main()
//   * main() == 0  -> tohost = 1 (PASS)
//     main() == n  -> tohost = (n << 1) | 1 (FAIL, n = failing check number)
#ifndef TOHOST
#define TOHOST 0x10000
#endif
#ifndef STACK_TOP
#define STACK_TOP 0xFFF0
#endif
        .section .text.init
        .globl _start
_start:
        li      sp, STACK_TOP
        la      t0, __bss_start
        la      t1, __bss_end
1:      bgeu    t0, t1, 2f
        sw      zero, 0(t0)
        addi    t0, t0, 4
        j       1b
2:      call    main
        bnez    a0, 3f
        li      a0, 1
        j       4f
3:      slli    a0, a0, 1
        ori     a0, a0, 1
4:      li      t0, TOHOST
        sw      a0, 0(t0)
5:      j       5b
