  class adder_agent extends uvm_agent;
    `uvm_component_utils(adder_agent)
    adder_sequencer sqr;
    adder_driver    drv;
    adder_monitor   mon;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      mon = adder_monitor::type_id::create("mon", this);
      if (get_is_active() == UVM_ACTIVE) begin
        sqr = adder_sequencer::type_id::create("sqr", this);
        drv = adder_driver::type_id::create("drv", this);
      end
    endfunction

    function void connect_phase(uvm_phase phase);
      if (get_is_active() == UVM_ACTIVE) drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
  endclass
