  class ipv4_header extends uvm_object
    implements packet_serializer_if, packet_parser_if,
               packet_validator_if;
    bit [7:0] type_of_service;
    bit [15:0] total_length;
    bit [15:0] identification;
    bit [15:0] flags_fragment_offset;
    bit [7:0] ttl;
    bit [7:0] protocol;
    bit [31:0] source_address;
    bit [31:0] destination_address;
    byte unsigned options[$];

    `uvm_object_utils(ipv4_header)

    function new(string name = "ipv4_header");
      super.new(name);
      type_of_service = 0;
      total_length = 20;
      identification = 0;
      flags_fragment_offset = 0;
      ttl = 64;
      protocol = 8'h11;
      source_address = 32'h0A000001;
      destination_address = 32'h0A000002;
    endfunction

    virtual function int unsigned serialize(ref byte unsigned bytes[$]);
      bit [15:0] checksum;
      bit [3:0] ihl = serialized_size() / 4;
      bytes.delete();
      bytes.push_back({4'h4, ihl});
      bytes.push_back(type_of_service);
      bytes.push_back(total_length[15:8]);
      bytes.push_back(total_length[7:0]);
      bytes.push_back(identification[15:8]);
      bytes.push_back(identification[7:0]);
      bytes.push_back(flags_fragment_offset[15:8]);
      bytes.push_back(flags_fragment_offset[7:0]);
      bytes.push_back(ttl);
      bytes.push_back(protocol);
      bytes.push_back(0);
      bytes.push_back(0);
      bytes.push_back(source_address[31:24]);
      bytes.push_back(source_address[23:16]);
      bytes.push_back(source_address[15:8]);
      bytes.push_back(source_address[7:0]);
      bytes.push_back(destination_address[31:24]);
      bytes.push_back(destination_address[23:16]);
      bytes.push_back(destination_address[15:8]);
      bytes.push_back(destination_address[7:0]);
      foreach (options[i]) bytes.push_back(options[i]);
      checksum = header_checksum(bytes);
      bytes[10] = checksum[15:8];
      bytes[11] = checksum[7:0];
      return bytes.size();
    endfunction

    virtual function int unsigned serialized_size();
      return 20 + options.size();
    endfunction

    virtual function bit parse(ref byte unsigned bytes[$]);
      int unsigned header_bytes;
      if (bytes.size() < 20) return 1'b0;
      if (bytes[0][7:4] != 4) return 1'b0;
      header_bytes = bytes[0][3:0] * 4;
      if (header_bytes < 20 || bytes.size() < header_bytes) return 1'b0;
      type_of_service = bytes[1];
      total_length = {bytes[2], bytes[3]};
      identification = {bytes[4], bytes[5]};
      flags_fragment_offset = {bytes[6], bytes[7]};
      ttl = bytes[8];
      protocol = bytes[9];
      source_address = {bytes[12], bytes[13], bytes[14], bytes[15]};
      destination_address = {bytes[16], bytes[17], bytes[18], bytes[19]};
      options.delete();
      for (int index = 20; index < header_bytes; index++)
        options.push_back(bytes[index]);
      return 1'b1;
    endfunction

    virtual function bit validate(ref string errors[$]);
      errors.delete();
      if ((20 + options.size()) % 4 != 0)
        errors.push_back("IPv4 header size is not 32-bit aligned");
      if (total_length < 20 + options.size())
        errors.push_back("IPv4 total length is smaller than the header");
      return (errors.size() == 0);
    endfunction

    local function bit [15:0] header_checksum(ref byte unsigned bytes[$]);
      int unsigned sum;
      bit [31:0] folded;
      sum = 0;
      for (int index = 0; index < bytes.size(); index += 2)
        sum += {bytes[index], (index + 1 < bytes.size())
                              ? bytes[index + 1] : 8'h00};
      folded = sum;
      while (folded > 32'hFFFF) folded = (folded & 32'hFFFF) +
                                           (folded >> 16);
      return ~folded[15:0];
    endfunction
  endclass

  class ipv4_packet extends base_packet;
    ipv4_header header;
    byte unsigned payload[$];

    `uvm_object_utils(ipv4_packet)

    function new(string name = "ipv4_packet");
      super.new(name);
      header = new("header");
    endfunction

    virtual function void build();
      header.total_length = header.serialized_size() + payload.size();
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
      int unsigned header_bytes;
      if (!header.parse(bytes)) return 1'b0;
      header_bytes = header.serialized_size();
      payload.delete();
      for (int index = header_bytes;
           index < bytes.size() && index < header.total_length; index++)
        payload.push_back(bytes[index]);
      data.delete();
      foreach (bytes[index]) data.push_back(bytes[index]);
      return 1'b1;
    endfunction

    virtual function bit validate(ref string errors[$]);
      errors.delete();
      return header.validate(errors) &&
             header.total_length == serialized_size();
    endfunction
  endclass
