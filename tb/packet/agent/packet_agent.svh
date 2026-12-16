  class packet_agent extends uvm_agent;
    `uvm_component_utils(packet_agent)
    uvm_sequencer #(base_packet) sqr;
    packet_driver drv;
    packet_monitor mon;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      sqr = uvm_sequencer#(base_packet)::type_id::create("sqr", this);
      drv = packet_driver::type_id::create("drv", this);
      mon = packet_monitor::type_id::create("mon", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
  endclass
