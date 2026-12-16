class adder_corner_test extends adder_base_test;
  `uvm_component_utils(adder_corner_test)
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  task run_phase(uvm_phase phase);
    adder_corner_seq seq = adder_corner_seq::type_id::create("seq");
    phase.raise_objection(this);
    seq.start(env.adder.agent.sqr);
    #100ns;
    phase.drop_objection(this);
  endtask
endclass
