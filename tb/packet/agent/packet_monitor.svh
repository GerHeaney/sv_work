  class packet_monitor extends uvm_monitor;
    `uvm_component_utils(packet_monitor)
    virtual packet_if vif;
    uvm_analysis_port #(packet_item) input_ap;
    uvm_analysis_port #(packet_item) length_ap;
    packet_item active_packet;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      input_ap = new("input_ap", this);
      length_ap = new("length_ap", this);
      if (!uvm_config_db#(virtual packet_if)::get(this, "", "packet_vif", vif))
        `uvm_fatal("NOPKTIF", "packet interface not set")
    endfunction

    task run_phase(uvm_phase phase);
      forever begin
        @(vif.mon_cb);
        if (vif.rst_n !== 1'b1) begin
          active_packet = null;
          continue;
        end

        if (vif.mon_cb.in_valid && vif.mon_cb.in_ready) begin
          int byte_count;
          if (vif.mon_cb.in_sop) begin
            active_packet = packet_item::type_id::create("packet");
            active_packet.clear();
          end
          if (active_packet != null) begin
            for (int lane = 0; lane < 4; lane++) begin
              if (vif.mon_cb.in_keep[lane]) begin
                active_packet.append_byte(
                  vif.mon_cb.in_data[lane*8 +: 8]);
              end
            end
            if (vif.mon_cb.in_eop) begin
              input_ap.write(active_packet);
              active_packet = null;
            end
          end
        end

        if (vif.mon_cb.out_valid) begin
          packet_item result = packet_item::type_id::create("packet_result");
          result.observed_length = vif.mon_cb.out_length;
          result.observed_destination_mac =
            vif.mon_cb.out_destination_mac;
          result.observed_source_mac = vif.mon_cb.out_source_mac;
          result.observed_ether_type = vif.mon_cb.out_ether_type;
          result.observed_ip_version = vif.mon_cb.out_ip_version;
          result.observed_status = vif.mon_cb.out_packet_status;
          result.observed_ip_protocol = vif.mon_cb.out_ip_protocol;
          if (result.observed_length >= 14)
            `uvm_info("PKT_MON", $sformatf(
              "Ethernet output dst=%012h src=%012h type=%04h ip_version=%0d status=%0d protocol=%02h",
              result.observed_destination_mac,
              result.observed_source_mac,
              result.observed_ether_type,
              result.observed_ip_version,
              result.observed_status,
              result.observed_ip_protocol), UVM_LOW)
          length_ap.write(result);
        end
      end
    endtask
  endclass
