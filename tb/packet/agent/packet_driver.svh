  class packet_driver extends uvm_driver #(base_packet);
    `uvm_component_utils(packet_driver)
    virtual packet_if vif;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      if (!uvm_config_db#(virtual packet_if)::get(this, "", "packet_vif", vif))
        `uvm_fatal("NOPKTIF", "packet interface not set")
    endfunction

    task run_phase(uvm_phase phase);
      vif.drv_cb.in_valid <= 0;
      vif.drv_cb.in_sop <= 0;
      vif.drv_cb.in_eop <= 0;
      wait (vif.rst_n === 1'b1);
      @(vif.drv_cb);

      forever begin
        seq_item_port.get_next_item(req);
        req.build();
        repeat (req.gap) @(vif.drv_cb);
        for (int offset = 0; offset < req.data.size(); offset += 4) begin
          logic [31:0] beat_data;
          logic [3:0] beat_keep;
          beat_data = '0;
          beat_keep = '0;
          for (int lane = 0; lane < 4; lane++) begin
            if (offset + lane < req.data.size()) begin
              beat_data[lane*8 +: 8] = req.data[offset + lane];
              beat_keep[lane] = 1'b1;
            end
          end
          while (!vif.drv_cb.in_ready) @(vif.drv_cb);
          vif.drv_cb.in_valid <= 1'b1;
          vif.drv_cb.in_data  <= beat_data;
          vif.drv_cb.in_keep  <= beat_keep;
          vif.drv_cb.in_sop   <= (offset == 0);
          vif.drv_cb.in_eop   <= ((offset + 4) >= req.data.size());
          @(vif.drv_cb);
        end
        vif.drv_cb.in_valid <= 0;
        vif.drv_cb.in_sop <= 0;
        vif.drv_cb.in_eop <= 0;
        seq_item_port.item_done();
      end
    endtask
  endclass
