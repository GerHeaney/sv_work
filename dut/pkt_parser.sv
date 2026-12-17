module pkt_parser (
  input  logic         clk,
  input  logic         rst_n,
  input  logic         s_axis_tvalid,
  output logic         s_axis_tready,
  input  logic [31:0]  s_axis_tdata,
  input  logic [3:0]   s_axis_tkeep,
  input  logic         s_axis_tlast,
  input  logic [3:0]   s_axis_tuser,
  output logic         m_axis_tvalid,
  input  logic         m_axis_tready,
  output logic [31:0]  m_axis_tdata,
  output logic [3:0]   m_axis_tkeep,
  output logic         m_axis_tlast,
  output logic [3:0]   m_axis_tuser,

  output logic         desc_valid,
  input  logic         desc_ready,
  output logic [16:0]  desc_length,
  output logic [47:0]  desc_dst_mac,
  output logic [47:0]  desc_src_mac,
  output logic [15:0]  desc_ether_type,
  output logic [1:0]   desc_vlan_count,
  output logic [11:0]  desc_outer_vid,
  output logic [11:0]  desc_inner_vid,
  output logic [3:0]   desc_ip_version,
  output logic [127:0] desc_src_ip,
  output logic [127:0] desc_dst_ip,
  output logic [7:0]   desc_ip_protocol,
  output logic [15:0]  desc_src_port,
  output logic [15:0]  desc_dst_port,
  output logic [31:0]  desc_flow_hash,
  output logic         desc_flow_valid,
  output logic         desc_checksum_error,
  output logic         desc_malformed,
  output logic         desc_unsupported,
  output logic [2:0]   desc_ingress_errors
);
  localparam logic [351:0] RSS_KEY =
    352'h6d5a56da255b0ec24167253d43a38fb0d0ca2bcbae7b30b477cb2da38030f20c6a42b73bbeac01fa6d5a56da;

  typedef struct packed {
    logic [16:0] length;
    logic [47:0] dst_mac, src_mac;
    logic [15:0] ether_type;
    logic [1:0] vlan_count;
    logic [11:0] outer_vid, inner_vid;
    logic [3:0] ip_version;
    logic [127:0] src_ip, dst_ip;
    logic [7:0] ip_protocol;
    logic [15:0] src_port, dst_port;
    logic [31:0] flow_hash;
    logic flow_valid, checksum_error, malformed, unsupported;
    logic [2:0] ingress_errors;
  } descriptor_t;

  typedef struct packed {
    logic [16:0] length;
    logic [47:0] dst_mac, src_mac;
    logic [15:0] ether_type;
    logic [1:0] vlan_count;
    logic [11:0] outer_vid, inner_vid;
    logic [7:0] type_offset, l3_offset;
    logic [7:0] type_hi, tci_hi, checksum_hi, fragment_hi;
    logic type_complete;
    logic [3:0] ip_version;
    logic [5:0] ihl_bytes;
    logic [15:0] ip_length;
    logic [127:0] src_ip, dst_ip;
    logic [7:0] ip_protocol;
    logic [15:0] src_port, dst_port;
    logic [20:0] checksum_sum;
    logic fragmented, unsupported;
  } parser_state_t;

  parser_state_t state, next_state;
  descriptor_t descriptor, completed;
  logic stream_slot_ready, descriptor_slot_ready, accept;
  integer lane;
  logic [16:0] pos;
  logic [7:0] octet;
  logic [15:0] current_type;
  logic [16:0] relative_pos, l4_offset;
  logic [21:0] folded_sum;
  logic header_complete, ip_length_ok, transport_complete;

  function automatic logic is_vlan(input logic [15:0] ether_type);
    return ether_type == 16'h8100 || ether_type == 16'h88a8;
  endfunction

  function automatic logic is_ipv6_extension(input logic [7:0] protocol);
    case (protocol)
      8'd0, 8'd43, 8'd44, 8'd50, 8'd51, 8'd60, 8'd135,
      8'd139, 8'd140, 8'd253, 8'd254: return 1'b1;
      default: return 1'b0;
    endcase
  endfunction

  function automatic logic [31:0] toeplitz(
    input logic [127:0] src, input logic [127:0] dst,
    input logic [7:0] protocol, input logic [15:0] src_port, dst_port,
    input logic ipv6
  );
    logic [295:0] tuple_bits;
    logic [31:0] hash;
    integer bit_index;
    begin
      if (ipv6)
        tuple_bits = {src, dst, protocol, src_port, dst_port};
      else
        tuple_bits = {src[31:0], dst[31:0], protocol, src_port, dst_port,
                      192'b0};
      hash = '0;
      for (bit_index = 0; bit_index < 296; bit_index = bit_index + 1)
        if ((ipv6 || bit_index < 104) && tuple_bits[295-bit_index])
          hash = hash ^ RSS_KEY[351-bit_index -: 32];
      return hash;
    end
  endfunction

  assign stream_slot_ready = !m_axis_tvalid || m_axis_tready;
  assign descriptor_slot_ready = !desc_valid || desc_ready;
  assign s_axis_tready = stream_slot_ready &&
                         (!s_axis_tlast || descriptor_slot_ready);
  assign accept = s_axis_tvalid && s_axis_tready;

  assign desc_length = descriptor.length;
  assign desc_dst_mac = descriptor.dst_mac;
  assign desc_src_mac = descriptor.src_mac;
  assign desc_ether_type = descriptor.ether_type;
  assign desc_vlan_count = descriptor.vlan_count;
  assign desc_outer_vid = descriptor.outer_vid;
  assign desc_inner_vid = descriptor.inner_vid;
  assign desc_ip_version = descriptor.ip_version;
  assign desc_src_ip = descriptor.src_ip;
  assign desc_dst_ip = descriptor.dst_ip;
  assign desc_ip_protocol = descriptor.ip_protocol;
  assign desc_src_port = descriptor.src_port;
  assign desc_dst_port = descriptor.dst_port;
  assign desc_flow_hash = descriptor.flow_hash;
  assign desc_flow_valid = descriptor.flow_valid;
  assign desc_checksum_error = descriptor.checksum_error;
  assign desc_malformed = descriptor.malformed;
  assign desc_unsupported = descriptor.unsupported;
  assign desc_ingress_errors = descriptor.ingress_errors;

  always_comb begin
    next_state = state;
    if (s_axis_tuser[0]) begin
      next_state = '0;
      next_state.type_offset = 8'd12;
    end
    pos = '0;
    octet = '0;
    current_type = '0;
    relative_pos = '0;
    l4_offset = '0;
    for (lane = 0; lane < 4; lane = lane + 1) begin
      if (s_axis_tkeep[lane]) begin
        pos = next_state.length;
        octet = s_axis_tdata[lane*8 +: 8];
        if (pos < 6)
          next_state.dst_mac = {next_state.dst_mac[39:0], octet};
        else if (pos < 12)
          next_state.src_mac = {next_state.src_mac[39:0], octet};

        if (!next_state.type_complete && pos == next_state.type_offset)
          next_state.type_hi = octet;
        if (!next_state.type_complete && pos == next_state.type_offset + 1) begin
          current_type = {next_state.type_hi, octet};
          next_state.ether_type = current_type;
          if (is_vlan(current_type) && next_state.vlan_count < 2) begin
            next_state.vlan_count = next_state.vlan_count + 1'b1;
          end else begin
            next_state.type_complete = 1'b1;
            next_state.l3_offset = next_state.type_offset + 2;
            if (is_vlan(current_type))
              next_state.unsupported = 1'b1;
          end
        end
        if (!next_state.type_complete && next_state.vlan_count != 0 &&
            pos == next_state.type_offset + 2)
          next_state.tci_hi = octet;
        if (!next_state.type_complete && next_state.vlan_count != 0 &&
            pos == next_state.type_offset + 3) begin
          if (next_state.vlan_count == 1)
            next_state.outer_vid = {next_state.tci_hi[3:0], octet};
          else
            next_state.inner_vid = {next_state.tci_hi[3:0], octet};
          next_state.type_offset = next_state.type_offset + 4;
        end

        if (next_state.type_complete && pos >= next_state.l3_offset) begin
          relative_pos = pos - next_state.l3_offset;
          if (next_state.ether_type == 16'h0800) begin
            if (relative_pos == 0) begin
              next_state.ip_version = octet[7:4];
              next_state.ihl_bytes = {octet[3:0], 2'b00};
            end
            if (relative_pos == 2) next_state.ip_length[15:8] = octet;
            if (relative_pos == 3) next_state.ip_length[7:0] = octet;
            if (relative_pos == 6) next_state.fragment_hi = octet;
            if (relative_pos == 7)
              next_state.fragmented = (next_state.fragment_hi[5:0] != 0 ||
                                       octet != 0);
            if (relative_pos == 9) next_state.ip_protocol = octet;
            if (relative_pos >= 12 && relative_pos < 16)
              next_state.src_ip = {next_state.src_ip[119:0], octet};
            if (relative_pos >= 16 && relative_pos < 20)
              next_state.dst_ip = {next_state.dst_ip[119:0], octet};
            if (relative_pos < next_state.ihl_bytes) begin
              if (!relative_pos[0])
                next_state.checksum_hi = octet;
              else
                next_state.checksum_sum = next_state.checksum_sum +
                                          {next_state.checksum_hi, octet};
            end
            l4_offset = next_state.ihl_bytes;
          end else if (next_state.ether_type == 16'h86dd) begin
            if (relative_pos == 0) next_state.ip_version = octet[7:4];
            if (relative_pos == 4) next_state.ip_length[15:8] = octet;
            if (relative_pos == 5) next_state.ip_length[7:0] = octet;
            if (relative_pos == 6) next_state.ip_protocol = octet;
            if (relative_pos >= 8 && relative_pos < 24)
              next_state.src_ip = {next_state.src_ip[119:0], octet};
            if (relative_pos >= 24 && relative_pos < 40)
              next_state.dst_ip = {next_state.dst_ip[119:0], octet};
            l4_offset = 40;
          end
          if ((next_state.ether_type == 16'h0800 ||
               next_state.ether_type == 16'h86dd) &&
              (next_state.ip_protocol == 8'd6 ||
               next_state.ip_protocol == 8'd17)) begin
            if (relative_pos == l4_offset) next_state.src_port[15:8] = octet;
            if (relative_pos == l4_offset + 1) next_state.src_port[7:0] = octet;
            if (relative_pos == l4_offset + 2) next_state.dst_port[15:8] = octet;
            if (relative_pos == l4_offset + 3) next_state.dst_port[7:0] = octet;
          end
        end
        if (next_state.length != 17'h1ffff)
          next_state.length = next_state.length + 1'b1;
      end
    end

    completed = '0;
    completed.length = next_state.length;
    completed.dst_mac = next_state.dst_mac;
    completed.src_mac = next_state.src_mac;
    completed.ether_type = next_state.ether_type;
    completed.vlan_count = next_state.vlan_count;
    completed.outer_vid = next_state.outer_vid;
    completed.inner_vid = next_state.inner_vid;
    completed.ip_version = next_state.ip_version;
    completed.src_ip = next_state.src_ip;
    completed.dst_ip = next_state.dst_ip;
    completed.ip_protocol = next_state.ip_protocol;
    completed.src_port = next_state.src_port;
    completed.dst_port = next_state.dst_port;
    completed.ingress_errors = s_axis_tuser[3:1];
    completed.unsupported = next_state.unsupported;
    completed.malformed = !next_state.type_complete;
    folded_sum = {1'b0, next_state.checksum_sum[15:0]} +
                 (next_state.checksum_sum >> 16);
    folded_sum = {6'b0, folded_sum[15:0]} + (folded_sum >> 16);
    header_complete = 1'b0;
    ip_length_ok = 1'b0;
    transport_complete = 1'b0;
    if (next_state.ether_type == 16'h0800 && next_state.type_complete) begin
      header_complete = next_state.ihl_bytes >= 20 &&
                        next_state.length >= next_state.l3_offset +
                                             next_state.ihl_bytes;
      ip_length_ok = next_state.ip_length >= next_state.ihl_bytes &&
                     next_state.length >= next_state.l3_offset +
                                          next_state.ip_length;
      completed.malformed = next_state.ip_version != 4 ||
                            !header_complete || !ip_length_ok;
      completed.checksum_error = header_complete && folded_sum[15:0] != 16'hffff;
      completed.unsupported = completed.unsupported || next_state.fragmented;
      transport_complete = next_state.ip_length >= next_state.ihl_bytes + 4 &&
                           next_state.length >= next_state.l3_offset +
                                                next_state.ihl_bytes + 4;
    end else if (next_state.ether_type == 16'h86dd &&
                 next_state.type_complete) begin
      header_complete = next_state.length >= next_state.l3_offset + 40;
      ip_length_ok = next_state.length >= next_state.l3_offset + 40 +
                                         next_state.ip_length;
      completed.malformed = next_state.ip_version != 6 ||
                            !header_complete || !ip_length_ok;
      completed.unsupported = completed.unsupported ||
                              is_ipv6_extension(next_state.ip_protocol);
      transport_complete = next_state.ip_length >= 4 &&
                           next_state.length >= next_state.l3_offset + 44;
    end
    if (next_state.ether_type == 16'h0800 ||
        next_state.ether_type == 16'h86dd) begin
      if ((next_state.ip_protocol == 8'd6 || next_state.ip_protocol == 8'd17) &&
          !completed.unsupported) begin
        if (!transport_complete)
          completed.malformed = 1'b1;
        completed.flow_valid = !completed.malformed && !completed.checksum_error;
        if (completed.flow_valid)
          completed.flow_hash = toeplitz(next_state.src_ip, next_state.dst_ip,
                                         next_state.ip_protocol,
                                         next_state.src_port, next_state.dst_port,
                                         next_state.ether_type == 16'h86dd);
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= '0;
      m_axis_tvalid <= 1'b0;
      m_axis_tdata <= '0;
      m_axis_tkeep <= '0;
      m_axis_tlast <= 1'b0;
      m_axis_tuser <= '0;
      desc_valid <= 1'b0;
      descriptor <= '0;
    end else begin
      if (stream_slot_ready) begin
        m_axis_tvalid <= accept;
        if (accept) begin
          m_axis_tdata <= s_axis_tdata;
          m_axis_tkeep <= s_axis_tkeep;
          m_axis_tlast <= s_axis_tlast;
          m_axis_tuser <= s_axis_tuser;
        end
      end
      if (descriptor_slot_ready) begin
        desc_valid <= accept && s_axis_tlast;
        if (accept && s_axis_tlast)
          descriptor <= completed;
      end
      if (accept)
        state <= next_state;
    end
  end
endmodule
