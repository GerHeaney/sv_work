  class adder_corner_seq extends uvm_sequence #(adder_item);
    `uvm_object_utils(adder_corner_seq)
    function new(string name = "adder_corner_seq"); super.new(name); endfunction

    task body();
      bit [7:0] vals[] = '{8'h00, 8'h01, 8'h7F, 8'h80, 8'hFF};
      foreach (vals[i]) foreach (vals[j]) begin
        adder_item it = adder_item::type_id::create("it");
        start_item(it);
        it.do_rand();
        it.a = vals[i];
        it.b = vals[j];
        finish_item(it);
      end
    endtask
  endclass
