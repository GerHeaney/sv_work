  class packet_base_seq extends uvm_sequence #(base_packet);
    `uvm_object_utils(packet_base_seq)
    int unsigned packet_count = 10;
    int unsigned min_bytes = 1;
    int unsigned max_bytes = 9216;

    function new(string name = "packet_base_seq");
      super.new(name);
    endfunction

    task body();
      send_packet(1);
      send_packet(max_bytes);
      repeat (packet_count) send_packet($urandom_range(min_bytes, max_bytes));
    endtask

    task send_packet(int unsigned byte_count);
      packet_item item = packet_item::type_id::create("item");
      start_item(item);
      item.id_number = $urandom;
      item.make_random_packet(byte_count);
      item.reset_observation();
      finish_item(item);
    endtask
  endclass
