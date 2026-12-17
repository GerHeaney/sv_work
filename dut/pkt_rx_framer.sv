module pkt_rx_framer (
  input  logic        clk,
  input  logic        rst_n,
  input  logic [15:0] mtu,

  input  logic        s_axis_tvalid,
  output logic        s_axis_tready,
  input  logic [31:0] s_axis_tdata,
  input  logic [3:0]  s_axis_tkeep,
  input  logic        s_axis_tlast,
  input  logic [1:0]  s_axis_tuser,

  output logic        m_axis_tvalid,
  input  logic        m_axis_tready,
  output logic [31:0] m_axis_tdata,
  output logic [3:0]  m_axis_tkeep,
  output logic        m_axis_tlast,
  output logic [3:0]  m_axis_tuser
);
  logic active;
  logic [16:0] byte_count;
  logic [15:0] packet_mtu;
  logic crc_error, mtu_error, frame_error;
  logic slot_ready, abort_frame;
  logic [2:0] keep_count;
  logic keep_error;
  logic [17:0] next_count;
  logic next_crc_error, next_mtu_error, next_frame_error;

  assign slot_ready = !m_axis_tvalid || m_axis_tready;
  assign abort_frame = active && s_axis_tvalid && s_axis_tuser[0];
  assign s_axis_tready = slot_ready && !abort_frame;

  always_comb begin
    keep_count = {2'b0, s_axis_tkeep[0]} + {2'b0, s_axis_tkeep[1]} +
                 {2'b0, s_axis_tkeep[2]} + {2'b0, s_axis_tkeep[3]};
    keep_error = s_axis_tlast
               ? !(s_axis_tkeep == 4'b0001 || s_axis_tkeep == 4'b0011 ||
                   s_axis_tkeep == 4'b0111 || s_axis_tkeep == 4'b1111)
               : s_axis_tkeep != 4'b1111;
    next_count = {1'b0, active ? byte_count : 17'd0} + keep_count;
    next_crc_error = (active && crc_error) || s_axis_tuser[1];
    next_mtu_error = (active && mtu_error) ||
                     (next_count > {2'b0, active ? packet_mtu : mtu});
    next_frame_error = (active && frame_error) || keep_error ||
                       (!active && !s_axis_tuser[0]);
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      active <= 1'b0;
      byte_count <= '0;
      packet_mtu <= '0;
      crc_error <= 1'b0;
      mtu_error <= 1'b0;
      frame_error <= 1'b0;
      m_axis_tvalid <= 1'b0;
      m_axis_tdata <= '0;
      m_axis_tkeep <= '0;
      m_axis_tlast <= 1'b0;
      m_axis_tuser <= '0;
    end else if (slot_ready) begin
      m_axis_tvalid <= 1'b0;
      if (abort_frame) begin
        // A zero-keep terminal beat closes the incomplete frame; it is not data.
        m_axis_tvalid <= 1'b1;
        m_axis_tdata <= '0;
        m_axis_tkeep <= '0;
        m_axis_tlast <= 1'b1;
        m_axis_tuser <= {1'b1, mtu_error, crc_error, 1'b0};
        active <= 1'b0;
      end else if (s_axis_tvalid) begin
        m_axis_tvalid <= 1'b1;
        m_axis_tdata <= s_axis_tdata;
        m_axis_tkeep <= s_axis_tkeep;
        m_axis_tlast <= s_axis_tlast;
        m_axis_tuser <= {next_frame_error, next_mtu_error,
                         next_crc_error, !active};
        active <= !s_axis_tlast;
        if (!active)
          packet_mtu <= mtu;
        byte_count <= next_count[17] ? 17'h1ffff : next_count[16:0];
        crc_error <= next_crc_error;
        mtu_error <= next_mtu_error;
        frame_error <= next_frame_error;
      end
    end
  end
endmodule
