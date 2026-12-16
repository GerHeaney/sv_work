module top;
  import uvm_pkg::*;
  import tb_pkg::*;
  `include "uvm_macros.svh"

  logic clk = 0, rst_n = 0;
  always #5 clk = ~clk;
  initial begin
    repeat (4) @(posedge clk);
    rst_n = 1;
  end

  adder_if vif (clk, rst_n);
  packet_if packet_vif (clk, rst_n);

  adder adder_dut (
    .clk(clk), .rst_n(rst_n),
    .in_valid(vif.in_valid), .in_ready(vif.in_ready),
    .a(vif.a), .b(vif.b),
    .out_valid(vif.out_valid), .sum(vif.sum)
  );

  packet_capture packet_dut (
    .clk(clk), .rst_n(rst_n),
    .in_valid(packet_vif.in_valid),
    .in_ready(packet_vif.in_ready),
    .in_data(packet_vif.in_data),
    .in_keep(packet_vif.in_keep),
    .in_sop(packet_vif.in_sop),
    .in_eop(packet_vif.in_eop),
    .out_valid(packet_vif.out_valid),
    .packet_length(packet_vif.out_length),
    .destination_mac(packet_vif.out_destination_mac),
    .source_mac(packet_vif.out_source_mac),
    .ether_type(packet_vif.out_ether_type),
    .ip_version(packet_vif.out_ip_version),
    .packet_status(packet_vif.out_packet_status),
    .ip_protocol(packet_vif.out_ip_protocol)
  );

  initial begin
    uvm_config_db#(virtual adder_if)::set(null, "*", "vif", vif);
    uvm_config_db#(virtual packet_if)::set(null, "*", "packet_vif", packet_vif);
    run_test();   // pick test with +UVM_TESTNAME=...
  end
endmodule
