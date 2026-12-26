// ============================================================================
// three_sipp_es_fpga.sv — Synthesizable FPGA SoC for 3-SIPP-ESR (RV32IMC, 3-stage).
//
// Board-independent minimal SoC: the core, a unified dual-port block RAM
// ($readmemh init), UART, LEDs, a minimal CLINT and tohost. The JTAG Debug Module
// is not instantiated here (the debug pins are tied off).
//
// The core presents an address one clock before the data, so the block RAM is
// clocked on the same rising edge as everything else. Peripherals see the
// registered address phase.
//
// Address map:
//   0x0000_0000.. : RAM (MEM_WORDS words)   0x1000_0000 : UART
//   0x0200_0000   : CLINT                    0x2000_0000 : tohost
//   0x2000_1000   : LED register
// ============================================================================
`include "three_sipp_esr_pkg.sv"


module three_sipp_es_fpga
  import three_sipp_es_pkg::*;
#(
  parameter int CLK_HZ     = 50_000_000,
  parameter int UART_BAUD  = 115_200,
  parameter int MEM_WORDS  = 4096,
  parameter     MEMFILE    = ""
)(
  input  wire        clk,
  input  wire        rst,
  output reg  [7:0]  leds,
  output wire        serial_tx,
  input  wire        serial_rx,
  output reg  [31:0] tohost,
  output reg         tohost_we
);
  localparam int AW = $clog2(MEM_WORDS);

  (* ram_style = "block" *) reg [31:0] mem [0:MEM_WORDS-1];
  initial if (MEMFILE != "") $readmemh(MEMFILE, mem);

  wire [31:0] imem_addr;
  wire        imem_en;
  reg  [31:0] imem_rdata;
  wire [31:0] core_daddr, core_dwdata;      // address phase, straight from the core
  wire        core_dre, core_dwe;
  wire [3:0]  core_dbe;
  reg  [31:0] dmem_addr, dmem_wdata;        // the same, registered (data phase)
  reg         dmem_re, dmem_we;
  reg  [31:0] dmem_ram_rdata;
  logic [31:0] dmem_rdata;

  reg  [63:0] mtime, mtimecmp;
  reg         msip;
  wire        irq_timer = (mtime >= mtimecmp);
  wire        irq_soft  = msip;

  three_sipp_es_core u_core (
    .clk(clk), .rst(rst),
    .imem_addr(imem_addr), .imem_en(imem_en), .imem_rdata(imem_rdata),
    .dmem_addr(core_daddr), .dmem_re(core_dre), .dmem_we(core_dwe),
    .dmem_be(core_dbe), .dmem_wdata(core_dwdata), .dmem_rdata(dmem_rdata),
    .irq_timer(irq_timer), .irq_soft(irq_soft), .irq_ext(1'b0),
    .retire_valid(), .retire_pc(), .retire_instr(),
    .retire_rd_we(), .retire_rd(), .retire_rd_val(),
    .dbg_haltreq(1'b0), .dbg_resumereq(1'b0), .dbg_halted(),
    .dbg_ar_valid(1'b0), .dbg_ar_write(1'b0), .dbg_ar_csr(1'b0),
    .dbg_ar_regno(12'd0), .dbg_ar_wdata(32'd0), .dbg_ar_rdata(), .dbg_ar_done()
  );

  // Port A: Instruction read (BRAM)
  always_ff @(posedge clk) begin
    if (imem_en) imem_rdata <= mem[imem_addr[AW+1:2]];
  end

  always_ff @(posedge clk) begin
    dmem_addr  <= core_daddr;
    dmem_wdata <= core_dwdata;
    dmem_re    <= core_dre && !rst;
    dmem_we    <= core_dwe && !rst;
  end

  wire in_ram    = (dmem_addr < MEM_WORDS*4);
  wire uart_sel  = (dmem_addr[31:16] == 16'h1000);
  wire clint_sel = (dmem_addr[31:16] == 16'h0200);
  wire led_sel   = (dmem_addr == 32'h2000_1000);
  wire tohost_sel= (dmem_addr == 32'h2000_0000);
  wire        core_ram = (core_daddr < MEM_WORDS*4);
  wire [AW-1:0] didx = core_daddr[AW+1:2];

  // Port B: Data read & write (BRAM)
  always_ff @(posedge clk) begin
    if (core_dwe && core_ram && !rst) begin
      if (core_dbe[0]) mem[didx][7:0]   <= core_dwdata[7:0];
      if (core_dbe[1]) mem[didx][15:8]  <= core_dwdata[15:8];
      if (core_dbe[2]) mem[didx][23:16] <= core_dwdata[23:16];
      if (core_dbe[3]) mem[didx][31:24] <= core_dwdata[31:24];
    end
    dmem_ram_rdata <= mem[didx];
  end

  wire [7:0] uart_rdata; wire uart_tx_irq, uart_rx_irq;
  three_sipp_es_uart #(.CLK_HZ(CLK_HZ), .BAUD(UART_BAUD)) u_uart (
    .clk(clk), .rst(rst), .addr(dmem_addr[3:0]), .wdata(dmem_wdata[7:0]),
    .we(dmem_we && uart_sel), .re(dmem_re && uart_sel), .rdata(uart_rdata),
    .serial_tx(serial_tx), .serial_rx(serial_rx),
    .tx_irq(uart_tx_irq), .rx_irq(uart_rx_irq)
  );

  wire [31:0] clint_rdata =
        (dmem_addr[15:0]==16'h0000) ? {31'b0, msip}     :
        (dmem_addr[15:0]==16'h4000) ? mtimecmp[31:0]    :
        (dmem_addr[15:0]==16'h4004) ? mtimecmp[63:32]   :
        (dmem_addr[15:0]==16'hBFF8) ? mtime[31:0]       :
        (dmem_addr[15:0]==16'hBFFC) ? mtime[63:32]      : 32'h0;

  always_comb begin
    if      (uart_sel)  dmem_rdata = {24'h0, uart_rdata};
    else if (clint_sel) dmem_rdata = clint_rdata;
    else if (in_ram)    dmem_rdata = dmem_ram_rdata;
    else                dmem_rdata = 32'h0;
  end

  always_ff @(posedge clk) begin
    tohost_we <= 1'b0;
    if (rst) begin
      mtime <= 64'd0; mtimecmp <= 64'hFFFF_FFFF_FFFF_FFFF; msip <= 1'b0; leds <= 8'h0;
    end else begin
      mtime <= mtime + 64'd1;
      if (dmem_we) begin
        if (clint_sel) begin
          if (dmem_addr[15:0]==16'h0000) msip           <= dmem_wdata[0];
          if (dmem_addr[15:0]==16'h4000) mtimecmp[31:0] <= dmem_wdata;
          if (dmem_addr[15:0]==16'h4004) mtimecmp[63:32]<= dmem_wdata;
        end else if (led_sel)   leds <= dmem_wdata[7:0];
        else if (tohost_sel) begin tohost <= dmem_wdata; tohost_we <= 1'b1; end
      end
    end
  end
endmodule

`default_nettype wire
