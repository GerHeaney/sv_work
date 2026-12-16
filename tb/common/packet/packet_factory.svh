  class packet_factory extends uvm_object;
    `uvm_object_utils(packet_factory)

    function new(string name = "packet_factory");
      super.new(name);
    endfunction

    static function base_packet create_ethernet_packet(
      ref byte unsigned bytes[$]
    );
      ethernet_packet packet;
      byte unsigned network_bytes[$];
      packet = ethernet_packet::type_id::create("ethernet_packet");
      if (!packet.header.parse(bytes)) return null;

      network_bytes.delete();
      for (int index = packet.header.serialized_size();
           index < bytes.size(); index++)
        network_bytes.push_back(bytes[index]);

      case (packet.header.ether_type)
        16'h0800: begin
          ipv4_packet ipv4;
          ipv4 = ipv4_packet::type_id::create("ipv4_packet");
          if (!ipv4.parse(network_bytes)) return null;
          packet.payload = ipv4;
        end
        16'h86DD: begin
          ipv6_packet ipv6;
          ipv6 = ipv6_packet::type_id::create("ipv6_packet");
          if (!ipv6.parse(network_bytes)) return null;
          packet.payload = ipv6;
        end
        default: begin
          raw_packet raw;
          raw = raw_packet::type_id::create("raw_packet");
          void'(raw.parse(network_bytes));
          packet.payload = raw;
        end
      endcase

      packet.data.delete();
      foreach (bytes[i]) packet.data.push_back(bytes[i]);
      return packet;
    endfunction
  endclass
