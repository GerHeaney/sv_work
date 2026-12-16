  class adder_driver extends uvm_driver #(adder_item);
    `uvm_component_utils(adder_driver)
    virtual adder_if vif;
    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      if (!uvm_config_db#(virtual adder_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "virtual interface not set")
    endfunction

    task run_phase(uvm_phase phase);
      vif.drv_cb.in_valid <= 0;
      wait (vif.rst_n === 1'b1);
      @(vif.drv_cb);
      forever begin
        seq_item_port.get_next_item(req);
        repeat (req.gap) @(vif.drv_cb);
        while (!vif.drv_cb.in_ready) @(vif.drv_cb);
        vif.drv_cb.in_valid <= 1;
        vif.drv_cb.a <= req.a;
        vif.drv_cb.b <= req.b;
        @(vif.drv_cb);
        vif.drv_cb.in_valid <= 0;
        seq_item_port.item_done();
      end
    endtask
  endclass
