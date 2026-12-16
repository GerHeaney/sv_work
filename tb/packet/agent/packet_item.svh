  class packet_item extends base_packet;
    int unsigned observed_length;
    bit [47:0] observed_destination_mac;
    bit [47:0] observed_source_mac;
    bit [15:0] observed_ether_type;
    bit [3:0] observed_ip_version;
    bit [1:0] observed_status;
    bit [7:0] observed_ip_protocol;

    `uvm_object_utils(packet_item)

    function new(string name = "packet_item");
      super.new(name);
    endfunction

    function void reset_observation();
      observed_length = 0;
      observed_destination_mac = '0;
      observed_source_mac = '0;
      observed_ether_type = '0;
      observed_ip_version = '0;
      observed_status = '0;
      observed_ip_protocol = '0;
    endfunction
  endclass
