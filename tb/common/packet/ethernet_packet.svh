  class ethernet_header extends uvm_object
    implements packet_serializer_if, packet_parser_if,
               packet_validator_if;
    byte unsigned destination_mac[6];
    byte unsigned source_mac[6];
    bit [15:0] ether_type;

    `uvm_object_utils(ethernet_header)

    function new(string name = "ethernet_header");
      super.new(name);
      destination_mac = '{8'hFF, 8'hFF, 8'hFF, 8'hFF, 8'hFF, 8'hFF};
      source_mac = '{8'h02, 8'h00, 8'h00, 8'h00, 8'h00, 8'h01};
      ether_type = 16'h0800;
    endfunction

    virtual function int unsigned serialize(ref byte unsigned bytes[$]);
      bytes.delete();
      foreach (destination_mac[i]) bytes.push_back(destination_mac[i]);
      foreach (source_mac[i]) bytes.push_back(source_mac[i]);
      bytes.push_back(ether_type[15:8]);
      bytes.push_back(ether_type[7:0]);
      return bytes.size();
    endfunction

    virtual function int unsigned serialized_size();
      return 14;
    endfunction

    virtual function bit parse(ref byte unsigned bytes[$]);
      if (bytes.size() < serialized_size()) return 1'b0;
      for (int index = 0; index < 6; index++)
        destination_mac[index] = bytes[index];
      for (int index = 0; index < 6; index++)
        source_mac[index] = bytes[index + 6];
      ether_type = {bytes[12], bytes[13]};
      return 1'b1;
    endfunction

    virtual function bit validate(ref string errors[$]);
      errors.delete();
      if (ether_type == 0) errors.push_back("EtherType is zero");
      return (errors.size() == 0);
    endfunction
  endclass

  class ethernet_packet extends base_packet;
    ethernet_header header;
    base_packet payload;

    `uvm_object_utils(ethernet_packet)

    function new(string name = "ethernet_packet");
      super.new(name);
      header = new("header");
      payload = raw_packet::type_id::create("payload");
    endfunction

    virtual function void build();
      payload.build();
      void'(serialize(data));
    endfunction

    virtual function int unsigned serialize(ref byte unsigned bytes[$]);
      byte unsigned encoded_header[$];
      byte unsigned encoded_payload[$];
      void'(header.serialize(encoded_header));
      void'(payload.serialize(encoded_payload));
      bytes.delete();
      foreach (encoded_header[i]) bytes.push_back(encoded_header[i]);
      foreach (encoded_payload[i]) bytes.push_back(encoded_payload[i]);
      return bytes.size();
    endfunction

    virtual function int unsigned serialized_size();
      return header.serialized_size() + payload.serialized_size();
    endfunction

    virtual function bit parse(ref byte unsigned bytes[$]);
      byte unsigned encoded_payload[$];
      if (!header.parse(bytes)) return 1'b0;
      encoded_payload.delete();
      for (int index = header.serialized_size();
           index < bytes.size(); index++)
        encoded_payload.push_back(bytes[index]);
      payload = raw_packet::type_id::create("payload");
      if (!payload.parse(encoded_payload)) return 1'b0;
      data.delete();
      foreach (bytes[index]) data.push_back(bytes[index]);
      return 1'b1;
    endfunction

    virtual function bit validate(ref string errors[$]);
      string header_errors[$];
      string payload_errors[$];
      bit header_ok = header.validate(header_errors);
      bit payload_ok = payload.validate(payload_errors);
      errors.delete();
      foreach (header_errors[i]) errors.push_back(header_errors[i]);
      foreach (payload_errors[i]) errors.push_back(payload_errors[i]);
      return header_ok && payload_ok;
    endfunction
  endclass
