  class packet_base_test extends uvm_test;
    `uvm_component_utils(packet_base_test)
    tb_env env;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      env = tb_env::type_id::create("env", this);
    endfunction

    task run_phase(uvm_phase phase);
      packet_base_seq seq = packet_base_seq::type_id::create("seq");
      phase.raise_objection(this);
      seq.packet_count = 10;
      seq.min_bytes = 1;
      seq.max_bytes = 9216;
      seq.start(env.packet.agent.sqr);
      #100ns;
      phase.drop_objection(this);
    endtask
  endclass
