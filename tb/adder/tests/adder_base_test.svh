  class adder_base_test extends uvm_test;
    `uvm_component_utils(adder_base_test)
    tb_env env;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      env = tb_env::type_id::create("env", this);
    endfunction

    function void end_of_elaboration_phase(uvm_phase phase);
      uvm_top.print_topology();
    endfunction

    task run_phase(uvm_phase phase);
      adder_base_seq seq = adder_base_seq::type_id::create("seq");
      phase.raise_objection(this);
      seq.start(env.adder.agent.sqr);
      #100ns;                       // drain pipeline
      phase.drop_objection(this);
    endtask
  endclass
