  class ethernet_unusual_test extends uvm_test;
    `uvm_component_utils(ethernet_unusual_test)
    tb_env env;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      env = tb_env::type_id::create("env", this);
    endfunction

    task run_phase(uvm_phase phase);
      ethernet_unusual_seq seq =
        ethernet_unusual_seq::type_id::create("seq");
      phase.raise_objection(this);
      seq.start(env.packet.agent.sqr);
      #100ns;
      phase.drop_objection(this);
    endtask
  endclass
