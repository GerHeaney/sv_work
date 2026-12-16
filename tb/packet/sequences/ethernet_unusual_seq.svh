  class ethernet_unusual_seq extends uvm_sequence #(base_packet);
    `uvm_object_utils(ethernet_unusual_seq)

    function new(string name = "ethernet_unusual_seq");
      super.new(name);
    endfunction

    task body();
      ethernet_packet ipv4_frame;
      ethernet_packet ipv6_frame;
      ipv4_packet ipv4;
      ipv6_packet ipv6;

      ipv4 = ipv4_packet::type_id::create("unusual_ipv4");
      ipv4.header.source_address = 32'h01020304;
      ipv4.header.destination_address = 32'hEFBEADDE;
      ipv4.header.protocol = 8'h99;
      ipv4.payload = '{8'hC0, 8'hFF, 8'hEE, 8'h42};

      ipv4_frame = ethernet_packet::type_id::create("multicast_ipv4");
      ipv4_frame.header.destination_mac =
        '{8'h01, 8'h00, 8'h5E, 8'hCA, 8'hFE, 8'hBA};
      ipv4_frame.header.source_mac =
        '{8'hDE, 8'hAD, 8'hBE, 8'hEF, 8'h12, 8'h34};
      ipv4_frame.header.ether_type = 16'h0800;
      ipv4_frame.payload = ipv4;

      ipv6 = ipv6_packet::type_id::create("unusual_ipv6");
      ipv6.header.source_address =
        128'hFE80000000000000DEADBEEFCAFEBABE;
      ipv6.header.destination_address =
        128'hFF0200000000000000000000000000AA;
      ipv6.header.next_header = 8'h3B;
      ipv6.header.flow_label = 20'hABCDE;
      ipv6.payload = '{8'hDE, 8'hAD, 8'h00, 8'hBE, 8'hEF};

      ipv6_frame = ethernet_packet::type_id::create("multicast_ipv6");
      ipv6_frame.header.destination_mac =
        '{8'h33, 8'h33, 8'h00, 8'h00, 8'h00, 8'hAA};
      ipv6_frame.header.source_mac =
        '{8'h02, 8'h11, 8'h22, 8'h33, 8'h44, 8'h55};
      ipv6_frame.header.ether_type = 16'h86DD;
      ipv6_frame.payload = ipv6;

      send_frame(ipv4_frame);
      send_frame(ipv6_frame);
    endtask

    task send_frame(ethernet_packet frame);
      string errors[$];
      frame.build();
      if (!frame.validate(errors))
        `uvm_fatal("ETH_VALIDATE", "Ethernet packet is invalid")
      `uvm_info("ETH_GEN", $sformatf(
        "Sending unusual frame length=%0d dst=%02h:%02h:%02h:%02h:%02h:%02h type=%04h",
        frame.serialized_size(),
        frame.header.destination_mac[0],
        frame.header.destination_mac[1],
        frame.header.destination_mac[2],
        frame.header.destination_mac[3],
        frame.header.destination_mac[4],
        frame.header.destination_mac[5],
        frame.header.ether_type), UVM_LOW)
      start_item(frame);
      finish_item(frame);
    endtask
  endclass
