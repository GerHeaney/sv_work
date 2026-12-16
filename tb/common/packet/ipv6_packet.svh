  class ipv6_header extends uvm_object
    implements packet_serializer_if, packet_parser_if,
               packet_validator_if;
    bit [7:0] traffic_class;
    bit [19:0] flow_label;
    bit [15:0] payload_length;
    bit [7:0] next_header;
    bit [7:0] hop_limit;
    bit [127:0] source_address;
    bit [127:0] destination_address;

    `uvm_object_utils(ipv6_header)

    function new(string name = "ipv6_header");
      super.new(name);
      traffic_class = 0;
      flow_label = 0;
      payload_length = 0;
      next_header = 8'h11;
      hop_limit = 64;
      source_address = 128'h20010DB8000000000000000000000001;
      destination_address = 128'h20010DB8000000000000000000000002;
    endfunction

    virtual function int unsigned serialize(ref byte unsigned bytes[$]);
      bit [31:0] first_word = {4'h6, traffic_class, flow_label};
      bytes.delete();
      for (int shift = 24; shift >= 0; shift -= 8)
        bytes.push_back(first_word[shift +: 8]);
      bytes.push_back(payload_length[15:8]);
      bytes.push_back(payload_length[7:0]);
      bytes.push_back(next_header);
      bytes.push_back(hop_limit);
      for (int shift = 120; shift >= 0; shift -= 8)
        bytes.push_back(source_address[shift +: 8]);
      for (int shift = 120; shift >= 0; shift -= 8)
        bytes.push_back(destination_address[shift +: 8]);
      return bytes.size();
    endfunction

    virtual function int unsigned serialized_size();
      return 40;
    endfunction

    virtual function bit parse(ref byte unsigned bytes[$]);
      bit [31:0] first_word;
      if (bytes.size() < serialized_size()) return 1'b0;
      first_word = {bytes[0], bytes[1], bytes[2], bytes[3]};
      if (first_word[31:28] != 6) return 1'b0;
      traffic_class = first_word[27:20];
      flow_label = first_word[19:0];
      payload_length = {bytes[4], bytes[5]};
      next_header = bytes[6];
      hop_limit = bytes[7];
      for (int index = 0; index < 16; index++)
        source_address[127-index*8 -: 8] = bytes[8 + index];
      for (int index = 0; index < 16; index++)
        destination_address[127-index*8 -: 8] = bytes[24 + index];
      return 1'b1;
    endfunction

    virtual function bit validate(ref string errors[$]);
      errors.delete();
      if (hop_limit == 0) errors.push_back("IPv6 hop limit is zero");
      return (errors.size() == 0);
    endfunction
  endclass

  class ipv6_packet extends base_packet;
    ipv6_header header;
    byte unsigned payload[$];

    `uvm_object_utils(ipv6_packet)

    function new(string name = "ipv6_packet");
      super.new(name);
      header = new("header");
    endfunction

    virtual function void build();
      header.payload_length = payload.size();
      void'(serialize(data));
    endfunction

    virtual function int unsigned serialize(ref byte unsigned bytes[$]);
      byte unsigned encoded_header[$];
      void'(header.serialize(encoded_header));
      bytes.delete();
      foreach (encoded_header[i]) bytes.push_back(encoded_header[i]);
      foreach (payload[i]) bytes.push_back(payload[i]);
      return bytes.size();
    endfunction

    virtual function int unsigned serialized_size();
      return header.serialized_size() + payload.size();
    endfunction

    virtual function bit parse(ref byte unsigned bytes[$]);
      if (!header.parse(bytes)) return 1'b0;
      payload.delete();
      for (int index = header.serialized_size(); index < bytes.size(); index++)
        payload.push_back(bytes[index]);
      data.delete();
      foreach (bytes[index]) data.push_back(bytes[index]);
      return 1'b1;
    endfunction

    virtual function bit validate(ref string errors[$]);
      errors.delete();
      return header.validate(errors) &&
             header.payload_length == payload.size();
    endfunction
  endclass
