  interface class packet_serializer_if;
    pure virtual function int unsigned serialize(ref byte unsigned bytes[$]);
    pure virtual function int unsigned serialized_size();
  endclass

  interface class packet_parser_if;
    pure virtual function bit parse(ref byte unsigned bytes[$]);
  endclass

  interface class packet_validator_if;
    pure virtual function bit validate(ref string errors[$]);
  endclass

  interface class packet_builder_if;
    pure virtual function void build();
  endclass
