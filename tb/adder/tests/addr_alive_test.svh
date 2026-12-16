class addr_alive_test extends adder_base_test;
  `uvm_component_utils(addr_alive_test)
  tb_env env;
  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    env = tb_env::type_id::create("env", this);
  endfunction

  function void end_of_elaboration_phase(uvm_phase phase);
    uvm_top.print_topology();
  endfunction

  task run_phase(uvm_phase phase);
    adder_base_seq seq = adder_base_seq::type_id::create("seq");
    phase.raise_objection(this);
    `uvm_info("ALIVE_TEST", "Starting 10 sequence batches", UVM_LOW)
    for (int batch = 1; batch <= 10; batch++) begin
      `uvm_info("ALIVE_TEST",
                $sformatf("Starting batch %0d/10 at %0t", batch, $time),
                UVM_LOW)
      seq.start(env.adder.agent.sqr);
      `uvm_info("ALIVE_TEST",
                $sformatf("Completed batch %0d/10 at %0t", batch, $time),
                UVM_LOW)
      #100ns;
    end
    `uvm_info("ALIVE_TEST", "All sequence batches completed", UVM_LOW)
    phase.drop_objection(this);

  endtask
endclass : addr_alive_test
