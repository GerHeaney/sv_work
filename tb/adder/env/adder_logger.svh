  class adder_logger extends base_logger;
    `uvm_component_utils(adder_logger)
    uvm_analysis_imp_in  #(adder_item, adder_logger) in_imp;
    uvm_analysis_imp_out #(adder_item, adder_logger) out_imp;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      in_imp  = new("in_imp", this);
      out_imp = new("out_imp", this);
    endfunction

    virtual function string get_default_log_file();
      return "adder.log";
    endfunction

    virtual function string get_log_header();
      return "time,direction,a,b,gap,sum";
    endfunction

    function void write_in(adder_item t);
      log_line($sformatf("%0t,IN,%0d,%0d,%0d,", $time, t.a, t.b, t.gap));
    endfunction

    function void write_out(adder_item t);
      log_line($sformatf("%0t,OUT,,,,%0d", $time, t.sum));
    endfunction
  endclass
