  class adder_base_seq extends uvm_sequence #(adder_item);
    `uvm_object_utils(adder_base_seq)
    int unsigned n = 20;
    function new(string name = "adder_base_seq"); super.new(name); endfunction

    task body();
      repeat (n) begin
        adder_item it = adder_item::type_id::create("it");
        start_item(it);
        it.do_rand();
        finish_item(it);
      end
    endtask
  endclass
