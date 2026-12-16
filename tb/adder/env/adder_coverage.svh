  class adder_coverage extends uvm_subscriber #(adder_item);
    `uvm_component_utils(adder_coverage)
    // Manual coverage (covergroups need a full license); bins: 0, low, high, 255
    int hits[4][4];
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    local function int bin_of(bit [7:0] v);
      if (v == 0) return 0;
      if (v < 128) return 1;
      if (v < 255) return 2;
      return 3;
    endfunction
    function void write(adder_item t);
      hits[bin_of(t.a)][bin_of(t.b)]++;
    endfunction
    function void report_phase(uvm_phase phase);
      int covered = 0;
      foreach (hits[i, j]) if (hits[i][j] > 0) covered++;
      `uvm_info("COV", $sformatf("a x b bin coverage = %0d/16 (%0.1f%%)", covered, covered*100.0/16), UVM_NONE)
    endfunction
  endclass
