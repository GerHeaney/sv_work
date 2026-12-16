  virtual class base_packet extends uvm_sequence_item
    implements packet_serializer_if, packet_parser_if,
               packet_validator_if, packet_builder_if;
    byte unsigned data[$];
    int unsigned id_number;
    int unsigned gap;

    function new(string name = "base_packet");
      super.new(name);
    endfunction

    function int unsigned byte_count();
      return data.size();
    endfunction

    function void clear();
      data.delete();
      gap = 0;
    endfunction

    function void append_byte(byte unsigned value);
      data.push_back(value);
    endfunction

    function void make_random_packet(int unsigned packet_bytes);
      clear();
      repeat (packet_bytes) append_byte($urandom);
      gap = $urandom_range(0, 3);
    endfunction

    virtual function int unsigned serialize(ref byte unsigned bytes[$]);
      bytes.delete();
      foreach (data[index]) bytes.push_back(data[index]);
      return bytes.size();
    endfunction

    virtual function int unsigned serialized_size();
      return data.size();
    endfunction

    virtual function bit parse(ref byte unsigned bytes[$]);
      data.delete();
      foreach (bytes[index]) data.push_back(bytes[index]);
      return 1'b1;
    endfunction

    virtual function bit validate(ref string errors[$]);
      errors.delete();
      if (data.size() == 0) begin
        errors.push_back("packet has no bytes");
        return 1'b0;
      end
      return 1'b1;
    endfunction

    virtual function void build();
    endfunction
  endclass

  class raw_packet extends base_packet;
    `uvm_object_utils(raw_packet)

    function new(string name = "raw_packet");
      super.new(name);
    endfunction
  endclass
