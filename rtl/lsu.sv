// lsu.sv - load/store byte-lane logic (MEM stage).
//   store: SB/SH/SW -> byte enables + data replicated onto the right lanes
//   load : LB/LH sign-extend, LBU/LHU zero-extend, LW passes through
// Misaligned accesses are not supported (see docs/DESIGN_DECISIONS.md): an
// LH/SH at offset 1 or 3 and an LW/SW at offsets 1-3 use the aligned lanes.
module lsu (
    input  logic [1:0]  addr_lo,      // address[1:0]
    input  logic [2:0]  funct3,
    input  logic        mem_write,
    input  logic [31:0] store_data,   // rs2
    output logic [3:0]  be,
    output logic [31:0] wdata,
    input  logic [31:0] rdata,        // raw word from dmem
    output logic [31:0] load_data
);
  // ---------------- store
  always_comb begin
    case (funct3[1:0])
      2'b00:   begin be = 4'b0001 << addr_lo;             wdata = {24'b0, store_data[7:0]}  << {addr_lo, 3'b000}; end
      2'b01:   begin be = 4'b0011 << {addr_lo[1], 1'b0};  wdata = {16'b0, store_data[15:0]} << {addr_lo[1], 4'b0000}; end
      default: begin be = 4'b1111;                        wdata = store_data; end
    endcase
    if (!mem_write) be = 4'b0000;
  end

  // ---------------- load
  logic [7:0]  byte_sel;
  logic [15:0] half_sel;
  assign byte_sel = rdata[{addr_lo, 3'b000} +: 8];
  assign half_sel = rdata[{addr_lo[1], 4'b0000} +: 16];

  always_comb begin
    case (funct3)
      3'b000:  load_data = {{24{byte_sel[7]}}, byte_sel};    // LB
      3'b001:  load_data = {{16{half_sel[15]}}, half_sel};   // LH
      3'b100:  load_data = {24'b0, byte_sel};                // LBU
      3'b101:  load_data = {16'b0, half_sel};                // LHU
      default: load_data = rdata;                            // LW
    endcase
  end
endmodule
