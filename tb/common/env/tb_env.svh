  class tb_env extends uvm_env;
    `uvm_component_utils(tb_env)
    adder_env  adder;
    packet_env packet;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      adder  = adder_env::type_id::create("adder", this);
      packet = packet_env::type_id::create("packet", this);
    endfunction
  endclass
