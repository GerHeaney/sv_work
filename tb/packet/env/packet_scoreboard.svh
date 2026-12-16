  `uvm_analysis_imp_decl(_packet_in)
  `uvm_analysis_imp_decl(_packet_length)

  class packet_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(packet_scoreboard)
    uvm_analysis_imp_packet_in #(packet_item, packet_scoreboard) in_imp;
    uvm_analysis_imp_packet_length #(packet_item, packet_scoreboard) length_imp;
    int unsigned expected_length_q[$];
    bit [47:0] expected_destination_q[$];
    bit [47:0] expected_source_q[$];
    bit [15:0] expected_type_q[$];
    bit [3:0] expected_ip_version_q[$];
    bit [1:0] expected_status_q[$];
    bit [7:0] expected_protocol_q[$];
    int unsigned pass_count, fail_count;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      in_imp = new("in_imp", this);
      length_imp = new("length_imp", this);
    endfunction

    function void write_packet_in(packet_item item);
      expected_length_q.push_back(item.byte_count());
      expected_destination_q.push_back(read_u48(item, 0));
      expected_source_q.push_back(read_u48(item, 6));
      expected_type_q.push_back(item.byte_count() >= 14
        ? {item.data[12], item.data[13]} : '0);
      expected_ip_version_q.push_back(item.byte_count() >= 15
        ? item.data[14][7:4] : '0);
      if (item.byte_count() >= 14 &&
          {item.data[12], item.data[13]} == 16'h0800)
        expected_status_q.push_back(1);
      else if (item.byte_count() >= 14 &&
               {item.data[12], item.data[13]} == 16'h86DD)
        expected_status_q.push_back(2);
      else
        expected_status_q.push_back(0);
      if (item.byte_count() >= 24 &&
          {item.data[12], item.data[13]} == 16'h0800)
        expected_protocol_q.push_back(item.data[23]);
      else if (item.byte_count() >= 21 &&
               {item.data[12], item.data[13]} == 16'h86DD)
        expected_protocol_q.push_back(item.data[20]);
      else
        expected_protocol_q.push_back(0);
    endfunction

    function void write_packet_length(packet_item item);
      int unsigned expected_length;
      if (expected_length_q.size() == 0) begin
        `uvm_error("PKT_SB", "length received without an input packet")
        fail_count++;
        return;
      end
      expected_length = expected_length_q.pop_front();
      if (item.observed_length == expected_length) begin
        bit metadata_ok = 1'b1;
        bit [47:0] expected_destination =
          expected_destination_q.pop_front();
        bit [47:0] expected_source = expected_source_q.pop_front();
        bit [15:0] expected_type = expected_type_q.pop_front();
        bit [3:0] expected_ip_version = expected_ip_version_q.pop_front();
        bit [1:0] expected_status = expected_status_q.pop_front();
        bit [7:0] expected_protocol = expected_protocol_q.pop_front();
        if (expected_length >= 14 &&
            (item.observed_destination_mac !== expected_destination ||
             item.observed_source_mac !== expected_source ||
             item.observed_ether_type !== expected_type))
          metadata_ok = 1'b0;
        if (expected_length >= 15 &&
            item.observed_ip_version !== expected_ip_version)
          metadata_ok = 1'b0;
        if (item.observed_status !== expected_status ||
            item.observed_ip_protocol !== expected_protocol)
          metadata_ok = 1'b0;
        if (metadata_ok) pass_count++;
        else begin
          fail_count++;
          `uvm_error("PKT_SB", $sformatf(
            "Ethernet metadata mismatch dst=%012h src=%012h type=%04h ip=%0d",
            item.observed_destination_mac,
            item.observed_source_mac,
            item.observed_ether_type,
            item.observed_ip_version))
        end
      end
      else begin
        void'(expected_destination_q.pop_front());
        void'(expected_source_q.pop_front());
        void'(expected_type_q.pop_front());
        void'(expected_ip_version_q.pop_front());
        void'(expected_status_q.pop_front());
        void'(expected_protocol_q.pop_front());
        fail_count++;
        `uvm_error("PKT_SB", $sformatf(
          "length mismatch expected=%0d got=%0d",
          expected_length, item.observed_length))
      end
    endfunction

    function void check_phase(uvm_phase phase);
      if (expected_length_q.size() != 0)
        `uvm_error("PKT_SB", $sformatf(
          "%0d packet lengths were never reported",
          expected_length_q.size()))
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("PKT_SB",
                $sformatf("PASS=%0d FAIL=%0d", pass_count, fail_count),
                UVM_NONE)
    endfunction

    local function bit [47:0] read_u48(packet_item item, int offset);
      if (item.byte_count() < offset + 6) return '0;
      return {
        item.data[offset], item.data[offset + 1], item.data[offset + 2],
        item.data[offset + 3], item.data[offset + 4], item.data[offset + 5]
      };
    endfunction
  endclass
