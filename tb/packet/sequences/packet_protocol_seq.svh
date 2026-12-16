  class packet_protocol_seq extends uvm_sequence #(base_packet);
    `uvm_object_utils(packet_protocol_seq)

    function new(string name = "packet_protocol_seq");
      super.new(name);
    endfunction

    task body();
      ethernet_packet ethernet_ipv4 = create_ipv4_ethernet_packet();
      ethernet_packet ethernet_ipv6 = create_ipv6_ethernet_packet();
      send_packet(ethernet_ipv4);
      send_packet(ethernet_ipv6);
    endtask

    task send_packet(base_packet packet);
      byte unsigned serialized[$];
      string errors[$];
      base_packet parsed;
      packet.build();
      if (!packet.validate(errors))
        `uvm_fatal("PKT_VALIDATE", $sformatf(
          "packet validation failed: %s", errors.size() ? errors[0] : "unknown"))
      if (packet.serialize(serialized) == 0)
        `uvm_fatal("PKT_SERIALIZE", "packet serialized to zero bytes")
      parsed = packet_factory::create_ethernet_packet(serialized);
      if (parsed == null)
        `uvm_fatal("PKT_PARSE", "could not parse serialized Ethernet packet")
      start_item(packet);
      finish_item(packet);
    endtask

    local function ethernet_packet create_ipv4_ethernet_packet();
      ethernet_packet packet;
      ipv4_packet ipv4;
      packet = ethernet_packet::type_id::create("ethernet_ipv4");
      ipv4 = ipv4_packet::type_id::create("ipv4");
      ipv4.header.protocol = 8'h11;
      ipv4.payload.push_back(8'hDE);
      ipv4.payload.push_back(8'hAD);
      ipv4.payload.push_back(8'hBE);
      ipv4.payload.push_back(8'hEF);
      packet.header.ether_type = 16'h0800;
      packet.payload = ipv4;
      return packet;
    endfunction

    local function ethernet_packet create_ipv6_ethernet_packet();
      ethernet_packet packet;
      ipv6_packet ipv6;
      packet = ethernet_packet::type_id::create("ethernet_ipv6");
      ipv6 = ipv6_packet::type_id::create("ipv6");
      ipv6.header.next_header = 8'h11;
      ipv6.payload.push_back(8'hCA);
      ipv6.payload.push_back(8'hFE);
      packet.header.ether_type = 16'h86DD;
      packet.payload = ipv6;
      return packet;
    endfunction
  endclass
