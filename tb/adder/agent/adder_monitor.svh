  class adder_monitor extends uvm_monitor;
    `uvm_component_utils(adder_monitor)
    virtual adder_if vif;
    uvm_analysis_port #(adder_item) in_ap;    // observed inputs
    uvm_analysis_port #(adder_item) out_ap;   // observed outputs

    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      in_ap  = new("in_ap", this);
      out_ap = new("out_ap", this);
      if (!uvm_config_db#(virtual adder_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "virtual interface not set")
    endfunction

    task run_phase(uvm_phase phase);
      forever begin
        @(vif.mon_cb);
        if (vif.rst_n !== 1'b1) continue;
        if (vif.mon_cb.in_valid === 1'b1 &&
            vif.mon_cb.in_ready === 1'b1) begin
          adder_item it = adder_item::type_id::create("in_it");
          it.a = vif.mon_cb.a;
          it.b = vif.mon_cb.b;
          in_ap.write(it);
        end
        if (vif.mon_cb.out_valid === 1'b1) begin
          adder_item it = adder_item::type_id::create("out_it");
          it.sum = vif.mon_cb.sum;
          out_ap.write(it);
        end
      end
    endtask
  endclass
