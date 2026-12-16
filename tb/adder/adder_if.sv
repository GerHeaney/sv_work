interface adder_if (input logic clk, input logic rst_n);
  logic       in_valid;
  logic       in_ready;
  logic [7:0] a, b;
  logic       out_valid;
  logic [8:0] sum;

  clocking drv_cb @(posedge clk);
    default input #1step output #1;
    input in_ready;
    output in_valid, a, b;
  endclocking

  clocking mon_cb @(posedge clk);
    default input #1step;
    input in_valid, in_ready, a, b, out_valid, sum;
  endclocking
endinterface
