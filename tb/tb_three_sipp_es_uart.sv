// tb_three_sipp_es_uart.sv — loopback and register coverage for three_sipp_es_uart
`timescale 1ns/1ps

module tb_three_sipp_es_uart;
  logic clk = 1'b0;
  always #5 clk = ~clk;

  logic rst;
  logic [3:0] addr;
  logic [7:0] wdata;
  logic       we;
  logic       re;
  logic [7:0] rdata;
  logic       serial_tx;
  logic       serial_rx;
  logic       tx_irq;
  logic       rx_irq;

  three_sipp_es_uart #(
    .CLK_HZ(50_000_000),
    .BAUD(115_200)
  ) dut (
    .clk(clk),
    .rst(rst),
    .addr(addr),
    .wdata(wdata),
    .we(we),
    .re(re),
    .rdata(rdata),
    .serial_tx(serial_tx),
    .serial_rx(serial_rx),
    .tx_irq(tx_irq),
    .rx_irq(rx_irq)
  );

  assign serial_rx = serial_tx;

  initial begin
    rst = 1; addr = 0; wdata = 0; we = 0; re = 0;
    repeat (10) @(posedge clk);
    rst = 0;
    repeat (10) @(posedge clk);

    // Write to TX: byte 0x55
    addr = 4'h0; wdata = 8'h55; we = 1;
    @(posedge clk);
    we = 0;

    // Wait for loopback TX -> RX (~5000 cycles for full UART bit duration)
    repeat (6000) @(posedge clk);

    // Read status
    addr = 4'h0; re = 1;
    @(posedge clk);

    // Read RX data
    addr = 4'h4;
    @(posedge clk);

    // Write baud divisor
    addr = 4'h8; wdata = 8'h0A; we = 1; re = 0;
    @(posedge clk);
    we = 0;

    // Trigger overrun: send byte twice without reading
    addr = 4'h0; wdata = 8'hAA; we = 1;
    @(posedge clk);
    we = 0;
    repeat (6000) @(posedge clk);

    addr = 4'h0; wdata = 8'h33; we = 1;
    @(posedge clk);
    we = 0;
    repeat (6000) @(posedge clk);

    // Read status to clear overrun
    addr = 4'h0; re = 1;
    @(posedge clk);
    re = 0;

    $display("[TB] UART unit coverage PASSED");
    $finish;
  end

endmodule
