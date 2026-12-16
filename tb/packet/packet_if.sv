interface packet_if (input logic clk, input logic rst_n);
  logic        in_valid;
  logic        in_ready;
  logic [31:0] in_data;
  logic [3:0]  in_keep;
  logic        in_sop;
  logic        in_eop;
  logic        out_valid;
  logic [13:0] out_length;
  logic [47:0] out_destination_mac;
  logic [47:0] out_source_mac;
  logic [15:0] out_ether_type;
  logic [3:0]  out_ip_version;
  logic [1:0]  out_packet_status;
  logic [7:0]  out_ip_protocol;

  clocking drv_cb @(posedge clk);
    default input #1step output #1;
    input in_ready;
    output in_valid, in_data, in_keep, in_sop, in_eop;
  endclocking

  clocking mon_cb @(posedge clk);
    default input #1step;
    input in_valid, in_ready, in_data, in_keep, in_sop, in_eop,
          out_valid, out_length, out_destination_mac, out_source_mac,
          out_ether_type, out_ip_version, out_packet_status,
          out_ip_protocol;
  endclocking
endinterface
