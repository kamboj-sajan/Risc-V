// dmem.sv - data memory: WORDS x 32-bit with byte enables.
// Combinational read, synchronous write.  Accesses with any address bit set
// above the RAM range (e.g. the tohost MMIO address 0x0001_0000) never write
// RAM and read back as zero.  Loaded from the same +hex=<file> as imem so
// .rodata/.data are initialised.
module dmem #(
    parameter int WORDS = 16384               // 64 KiB
) (
    input  logic        clk,
    /* verilator lint_off UNUSEDSIGNAL */
    // addr[1:0] is consumed by the LSU (byte-lane steering), not here.
    input  logic [31:0] addr,
    /* verilator lint_on UNUSEDSIGNAL */
    input  logic [3:0]  be,                   // byte write enables (0 = no write)
    input  logic [31:0] wdata,                // store data already on its byte lanes
    output logic [31:0] rdata
);
  localparam int AW = $clog2(WORDS) + 2;

  logic [31:0] mem [0:WORDS-1];
  logic        in_range;

  assign in_range = (addr[31:AW] == '0);
  assign rdata    = in_range ? mem[addr[AW-1:2]] : 32'h0;

`ifdef MEM_INIT_FILE
  // Synthesis (scripts/synth.py): fixed image so the memory is not empty.
  initial $readmemh(`MEM_INIT_FILE, mem);
`elsif SYNTHESIS
`else
  initial begin : load_image
    string hexfile;
    if ($value$plusargs("hex=%s", hexfile)) $readmemh(hexfile, mem);
  end
`endif

  always_ff @(posedge clk) begin
    if (in_range) begin
      if (be[0]) mem[addr[AW-1:2]][7:0]   <= wdata[7:0];
      if (be[1]) mem[addr[AW-1:2]][15:8]  <= wdata[15:8];
      if (be[2]) mem[addr[AW-1:2]][23:16] <= wdata[23:16];
      if (be[3]) mem[addr[AW-1:2]][31:24] <= wdata[31:24];
    end
  end
endmodule
