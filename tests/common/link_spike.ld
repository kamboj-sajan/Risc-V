/* Spike cross-check variant of link.ld: same layout relocated to 0x8000_0000
   (Spike RAM base); tohost/fromhost exported for the Spike HTIF. */
OUTPUT_ARCH("riscv")
ENTRY(_start)

MEMORY
{
  RAM (rwx) : ORIGIN = 0x80000000, LENGTH = 0x10000
}

SECTIONS
{
  .text : {
    *(.text.init)
    *(.text .text.*)
  } > RAM
  .rodata : ALIGN(4) { *(.rodata .rodata.* .srodata .srodata.*) } > RAM
  .data   : ALIGN(4) { *(.data .data.* .sdata .sdata.* .tohost) } > RAM
  .bss (NOLOAD) : ALIGN(4) {
    __bss_start = .;
    *(.sbss .sbss.* .bss .bss.* COMMON)
    . = ALIGN(4);
    __bss_end = .;
  } > RAM
  _end = .;
  __stack_top = 0x8000FFF0;
  tohost = 0x80010000;
  fromhost = 0x80010040;
  ASSERT(_end <= 0x8000C000, "image too large: leave at least 16 KiB for the stack")
  /DISCARD/ : { *(.note.* .comment .eh_frame) }
}
