// arty_top.sv - Digilent Arty A7-100T. 100 MHz oscillator -> MMCM -> core clock.
// LEDs: 0 = clock locked, 1 = running, 2 = finished OK, 3 = finished with error.
module arty_top #(
  parameter int CLK_MHZ = 100,
  parameter bit SECURE  = 1'b0,
  parameter bit LOAD_STALL = 1'b1,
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
  parameter     MEMFILE = "firmware.mem"
)(
  input  wire       CLK100,
  input  wire       ck_rst,        // red RESET button, active low
  output wire [3:0] led,
  output wire       uart_rxd_out   // FPGA -> PC
);
  wire fb, clk_mmcm, clk, locked, done;
  wire [31:0] result;

  // Exact clocks in 5 MHz steps from 40 to 120 MHz (VCO kept at 800..1200 MHz).
  localparam real ODIV = (CLK_MHZ >= 80) ? 10.0 : (CLK_MHZ >= 60) ? 15.0 : 20.0;

  MMCME2_BASE #(
    .CLKIN1_PERIOD(10.0), .CLKFBOUT_MULT_F(CLK_MHZ * ODIV / 100.0), .DIVCLK_DIVIDE(1),
    .CLKOUT0_DIVIDE_F(ODIV)
  ) u_mmcm (
    .CLKIN1(CLK100), .CLKFBIN(fb), .CLKFBOUT(fb), .CLKOUT0(clk_mmcm),
    .LOCKED(locked), .PWRDWN(1'b0), .RST(1'b0));
  BUFG u_bufg (.I(clk_mmcm), .O(clk));

  (* ASYNC_REG = "TRUE" *) logic [3:0] rst_sync;
  wire arst = !ck_rst || !locked;
  always_ff @(posedge clk or posedge arst)
    if (arst) rst_sync <= '1; else rst_sync <= {rst_sync[2:0], 1'b0};

  arty_soc #(.SECURE(SECURE), .LOAD_STALL(LOAD_STALL), .ZB(ZB), .DEBUG(DEBUG), .TRIGGERS(TRIGGERS), .HPM(HPM), .FAST_DIV(FAST_DIV), .NPMP(NPMP), .BHT_BITS(BHT_BITS), .BTB_BITS(BTB_BITS), .GHR_BITS(GHR_BITS), .BTB_TGTW(BTB_TGTW), .BTB_TAGW(BTB_TAGW), .SMALL(SMALL), .CLK_HZ(CLK_MHZ * 1_000_000), .MEMFILE(MEMFILE)) u_soc (
    .clk, .rst(rst_sync[3]), .serial_tx(uart_rxd_out), .result, .done);

  assign led = {done && result != 0, done && result == 0, !done, locked};
endmodule
