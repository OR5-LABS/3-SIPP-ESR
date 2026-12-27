// arty_soc.sv - benchmark SoC for 3-SIPP-ESR on the Arty A7-100T.
// All block RAM is clocked on the rising edge: the core presents the address in one
// cycle and samples the data in the next (no wait states, no half-cycle paths).
//   0x0000_0000 IMEM 64 KB (code, rodata, .data image; data port read-only)
//   0x8000_0000 DRAM 32 KB
//   0x1000_0000 W: UART TX byte        0x1000_0004 R: bit0 = TX busy
//   0x2000_0000 W: done/result (LEDs)  0x2000_0008 R: free-running cycle counter
module arty_soc #(
  parameter int    CLK_HZ     = 100_000_000,
  parameter int    BAUD       = 115_200,
  parameter int    IMEM_WORDS = 16384,
  parameter int    DRAM_WORDS = 8192,
  parameter bit    SECURE     = 1'b0,
  parameter bit    LOAD_STALL = 1'b1,
  parameter bit ZB = 1'b1,
  parameter bit DEBUG = 1'b1,
  parameter bit TRIGGERS = 1'b1,
  parameter bit HPM = 1'b1,
  parameter bit FAST_DIV = 1'b1,
  parameter int NPMP = 8,
  parameter int BHT_BITS = 8,
  parameter int BTB_BITS = 7,
  parameter int GHR_BITS = 4,
  parameter int BTB_TGTW = 31,
  parameter int BTB_TAGW = 11,
  parameter bit SMALL = 1'b0,
  parameter        MEMFILE    = "firmware.mem"
)(
  input  wire         clk,
  input  wire         rst,
  output wire         serial_tx,
  output logic [31:0] result,
  output logic        done
);
  localparam int IAW = $clog2(IMEM_WORDS), DAW = $clog2(DRAM_WORDS);

  // address phase, straight from the core
  wire [31:0] imem_addr, dmem_addr, dmem_wdata;
  wire        dmem_re, dmem_we, imem_en;
  wire [3:0]  dmem_be;
  logic [31:0] imem_rdata, dmem_rdata;

  three_sipp_es_core #(.SECURE(SECURE), .LOAD_STALL(LOAD_STALL), .ZB(ZB), .DEBUG(DEBUG), .TRIGGERS(TRIGGERS), .HPM(HPM), .FAST_DIV(FAST_DIV), .NPMP(NPMP), .BHT_BITS(BHT_BITS), .BTB_BITS(BTB_BITS), .GHR_BITS(GHR_BITS), .BTB_TGTW(BTB_TGTW), .BTB_TAGW(BTB_TAGW), .SMALL(SMALL)) u_core (
    .clk, .rst, .imem_addr, .imem_en, .imem_rdata, .dmem_addr, .dmem_re, .dmem_we, .dmem_be,
    .dmem_wdata, .dmem_rdata, .irq_timer(1'b0), .irq_soft(1'b0), .irq_ext(1'b0),
    .retire_valid(), .retire_pc(), .retire_instr(), .retire_rd_we(), .retire_rd(), .retire_rd_val(),
    .dbg_haltreq(1'b0), .dbg_resumereq(1'b0), .dbg_halted(), .dbg_ar_valid(1'b0),
    .dbg_ar_write(1'b0), .dbg_ar_csr(1'b0), .dbg_ar_regno(12'd0), .dbg_ar_wdata(32'd0),
    .dbg_ar_rdata(), .dbg_ar_done());

  // ---- memories ----------------------------------------------------------
  (* ram_style = "block" *) logic [31:0] imem [0:IMEM_WORDS-1];
  (* ram_style = "block" *) logic [31:0] dram [0:DRAM_WORDS-1];
  initial $readmemh(MEMFILE, imem);

  logic [31:0] imem_q, dram_q;
  wire [DAW-1:0] didx = dmem_addr[DAW+1:2];
  wire dram_sel = dmem_addr[31];

  always_ff @(posedge clk) if (imem_en) imem_rdata <= imem[imem_addr[IAW+1:2]];
  always_ff @(posedge clk) imem_q     <= imem[dmem_addr[IAW+1:2]];
  always_ff @(posedge clk) begin
    for (int i = 0; i < 4; i++)
      if (dmem_we && dram_sel && dmem_be[i]) dram[didx][8*i +: 8] <= dmem_wdata[8*i +: 8];
    dram_q <= dram[didx];
  end

  // ---- peripherals: registered address phase -------------------------------
  logic [31:0] cycles, per_wdata;
  logic [1:0]  rsel;                  // 0 imem, 1 dram, 2 uart status, 3 cycle counter
  logic        tx_write, done_write;
  always_ff @(posedge clk) begin
    cycles     <= rst ? 32'd0 : cycles + 32'd1;
    per_wdata  <= dmem_wdata;
    tx_write   <= !rst && dmem_we && dmem_addr[31:28] == 4'h1 && !dmem_addr[2];
    done_write <= !rst && dmem_we && dmem_addr[31:28] == 4'h2 && !dmem_addr[3];
    rsel       <= dmem_addr[31] ? 2'd1 : dmem_addr[28] ? 2'd2 : dmem_addr[29] ? 2'd3 : 2'd0;
  end

  localparam int DIV = CLK_HZ / BAUD;
  logic [9:0] tx_shift;
  logic [3:0] tx_bits;
  logic [15:0] tx_cnt;
  // a byte still in the address-phase register also counts as busy
  wire tx_busy  = (tx_bits != 0) || tx_write;
  assign serial_tx = (tx_bits != 0) ? tx_shift[0] : 1'b1;

  always_ff @(posedge clk) begin
    if (rst) begin
      tx_bits <= 0; tx_cnt <= 0; tx_shift <= '1;
    end else if (tx_write && tx_bits == 0) begin
      tx_shift <= {1'b1, per_wdata[7:0], 1'b0}; tx_bits <= 4'd10; tx_cnt <= 16'(DIV-1);
    end else if (tx_bits != 0) begin
      if (tx_cnt == 0) begin
        tx_shift <= {1'b1, tx_shift[9:1]}; tx_bits <= tx_bits - 4'd1; tx_cnt <= 16'(DIV-1);
      end else tx_cnt <= tx_cnt - 16'd1;
    end
  end

  always_ff @(posedge clk) begin
    if (rst) begin done <= 1'b0; result <= '0; end
    else if (done_write) begin done <= 1'b1; result <= per_wdata; end
  end

  always_comb unique case (rsel)
    2'd0: dmem_rdata = imem_q;
    2'd1: dmem_rdata = dram_q;
    2'd2: dmem_rdata = {31'd0, tx_busy};
    2'd3: dmem_rdata = cycles;
  endcase

`ifdef VERILATOR
  always @(posedge clk) if (tx_write && tx_bits == 0) $write("%c", per_wdata[7:0]);
`endif
endmodule
