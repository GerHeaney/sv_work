  class adder_env extends uvm_env;
    `uvm_component_utils(adder_env)
    adder_agent      agent;
    adder_scoreboard sb;
    adder_coverage   cov;
    adder_logger     logger;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      agent  = adder_agent::type_id::create("agent", this);
      sb     = adder_scoreboard::type_id::create("sb", this);
      cov    = adder_coverage::type_id::create("cov", this);
      logger = adder_logger::type_id::create("logger", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agent.mon.in_ap.connect(sb.in_imp);
      agent.mon.out_ap.connect(sb.out_imp);
      agent.mon.in_ap.connect(cov.analysis_export);
      agent.mon.in_ap.connect(logger.in_imp);
      agent.mon.out_ap.connect(logger.out_imp);
    endfunction
  endclass
