  class adder_item extends uvm_sequence_item;
    bit [7:0]      a, b;
    int unsigned   gap;         // idle cycles before this item
    bit [8:0]      sum;         // observed result (monitor fills)

    // Starter edition has no randomize()/constraints license: use $urandom
    function void do_rand();
      a   = $urandom;
      b   = $urandom;
      gap = ($urandom_range(9) < 6) ? 0 : $urandom_range(1, 3);
    endfunction

    `uvm_object_utils_begin(adder_item)
      `uvm_field_int(a,   UVM_ALL_ON)
      `uvm_field_int(b,   UVM_ALL_ON)
      `uvm_field_int(gap, UVM_ALL_ON | UVM_NOCOMPARE)
      `uvm_field_int(sum, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "adder_item");
      super.new(name);
    endfunction
  endclass

  typedef uvm_sequencer #(adder_item) adder_sequencer;
