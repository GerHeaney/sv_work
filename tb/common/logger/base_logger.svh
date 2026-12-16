  virtual class base_logger extends uvm_component;
    string log_file;
    protected int log_fd;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      log_file = get_default_log_file();
      void'($value$plusargs("LOG_FILE=%s", log_file));
      log_fd = $fopen(log_file, "w");
      if (!log_fd)
        `uvm_fatal("LOG", $sformatf("could not open log file '%s'", log_file))
      log_line(get_log_header());
      `uvm_info("LOG", $sformatf("Transaction log: %s", log_file), UVM_LOW)
    endfunction

    function void report_phase(uvm_phase phase);
      $fclose(log_fd);
      `uvm_info("LOG", $sformatf("Closed transaction log: %s", log_file), UVM_LOW)
    endfunction

    pure virtual function string get_default_log_file();
    pure virtual function string get_log_header();

    protected function void log_line(string line);
      $fdisplay(log_fd, "%s", line);
    endfunction
  endclass
