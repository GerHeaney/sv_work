module pkt_sfb_fifo #(
  parameter int DATA_DEPTH = 8192,
  parameter int DESC_DEPTH = 16,
  parameter int DESC_WIDTH = 494
) (
  input  logic                  clk,
  input  logic                  rst_n,

  input  logic                  s_axis_tvalid,
  output logic                  s_axis_tready,
  input  logic [31:0]           s_axis_tdata,
  input  logic [3:0]            s_axis_tkeep,
  input  logic                  s_axis_tlast,
  input  logic [3:0]            s_axis_tuser,

  input  logic                  s_desc_valid,
  output logic                  s_desc_ready,
  input  logic [DESC_WIDTH-1:0] s_desc_data,
  input  logic                  s_desc_drop,

  output logic                  m_axis_tvalid,
  input  logic                  m_axis_tready,
  output logic [31:0]           m_axis_tdata,
  output logic [3:0]            m_axis_tkeep,
  output logic                  m_axis_tlast,
  output logic [3:0]            m_axis_tuser,

  output logic                  m_desc_valid,
  input  logic                  m_desc_ready,
  output logic [DESC_WIDTH-1:0] m_desc_data,

  output logic                  drop_fifo_full,
  output logic                  drop_filtered,
  output logic [DESC_WIDTH-1:0] drop_desc_data
);
  localparam int DATA_PTR_WIDTH = $clog2(DATA_DEPTH);
  localparam int DATA_COUNT_WIDTH = $clog2(DATA_DEPTH + 1);
  localparam int DESC_PTR_WIDTH = $clog2(DESC_DEPTH);
  localparam int DESC_COUNT_WIDTH = $clog2(DESC_DEPTH + 1);

  logic [40:0] data_memory [0:DATA_DEPTH-1];
  logic [DESC_WIDTH-1:0] desc_memory [0:DESC_DEPTH-1];
  logic [40:0] read_word;
  logic [DATA_PTR_WIDTH-1:0] write_ptr, frame_start, read_ptr;
  logic [DATA_COUNT_WIDTH-1:0] data_used, committed_words, frame_words;
  logic [DESC_PTR_WIDTH-1:0] desc_write_ptr, desc_read_ptr;
  logic [DESC_COUNT_WIDTH-1:0] desc_count;
  logic have_desc, held_drop, frame_done, frame_overflow;
  logic [DESC_WIDTH-1:0] held_desc;

  logic data_accept, desc_accept, desc_pop, prefetch, write_data;
  logic effective_drop, overflow_now, packet_complete, desc_full;
  logic commit_packet, rollback_packet;
  logic [DATA_COUNT_WIDTH-1:0] completed_words;
  logic [DATA_PTR_WIDTH-1:0] next_write_ptr;

  initial begin
    if (DATA_DEPTH < 2 || (DATA_DEPTH & (DATA_DEPTH - 1)) != 0)
      $fatal(1, "DATA_DEPTH must be a power of two and at least 2");
    if (DESC_DEPTH < 2 || (DESC_DEPTH & (DESC_DEPTH - 1)) != 0)
      $fatal(1, "DESC_DEPTH must be a power of two and at least 2");
    if (DESC_WIDTH < 1)
      $fatal(1, "DESC_WIDTH must be positive");
  end

  assign s_axis_tready = !frame_done;
  assign s_desc_ready = !have_desc;
  assign data_accept = s_axis_tvalid && s_axis_tready;
  assign desc_accept = s_desc_valid && s_desc_ready;
  assign m_desc_valid = desc_count != 0;
  assign m_desc_data = desc_memory[desc_read_ptr];
  assign desc_pop = m_desc_valid && m_desc_ready;
  assign drop_desc_data = held_desc;
  assign prefetch = committed_words != 0 &&
                    (!m_axis_tvalid || m_axis_tready);
  assign {m_axis_tdata, m_axis_tkeep, m_axis_tlast, m_axis_tuser} = read_word;

  always_comb begin
    effective_drop = have_desc ? held_drop : (desc_accept && s_desc_drop);
    overflow_now = frame_overflow ||
                   (data_accept && !effective_drop &&
                    data_used == DATA_DEPTH);
    write_data = data_accept && !effective_drop && !overflow_now;
    completed_words = frame_words + write_data;
    next_write_ptr = write_ptr + write_data;
    packet_complete = (frame_done || (data_accept && s_axis_tlast)) &&
                      (have_desc || desc_accept);
    desc_full = desc_count == DESC_DEPTH && !desc_pop;
    commit_packet = packet_complete && !effective_drop &&
                    !overflow_now && !desc_full;
    rollback_packet = packet_complete && !commit_packet;
  end

  // The synchronous read and independent write infer a simple dual-port RAM.
  always_ff @(posedge clk) begin
    if (write_data)
      data_memory[write_ptr] <=
        {s_axis_tdata, s_axis_tkeep, s_axis_tlast, s_axis_tuser};
    if (prefetch)
      read_word <= data_memory[read_ptr];
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      write_ptr <= '0;
      frame_start <= '0;
      read_ptr <= '0;
      data_used <= '0;
      committed_words <= '0;
      frame_words <= '0;
      desc_write_ptr <= '0;
      desc_read_ptr <= '0;
      desc_count <= '0;
      have_desc <= 1'b0;
      held_drop <= 1'b0;
      held_desc <= '0;
      frame_done <= 1'b0;
      frame_overflow <= 1'b0;
      m_axis_tvalid <= 1'b0;
      drop_fifo_full <= 1'b0;
      drop_filtered <= 1'b0;
    end else begin
      drop_fifo_full <= 1'b0;
      drop_filtered <= 1'b0;

      if (prefetch)
        read_ptr <= read_ptr + 1'b1;
      if (!m_axis_tvalid || m_axis_tready)
        m_axis_tvalid <= prefetch;

      data_used <= data_used + write_data - prefetch -
                   (rollback_packet ? completed_words : '0);
      committed_words <= committed_words - prefetch +
                         (commit_packet ? completed_words : '0);

      if (desc_pop)
        desc_read_ptr <= desc_read_ptr + 1'b1;
      case ({commit_packet, desc_pop})
        2'b10: desc_count <= desc_count + 1'b1;
        2'b01: desc_count <= desc_count - 1'b1;
        default: desc_count <= desc_count;
      endcase
      if (commit_packet) begin
        desc_memory[desc_write_ptr] <= have_desc ? held_desc : s_desc_data;
        desc_write_ptr <= desc_write_ptr + 1'b1;
      end

      if (desc_accept) begin
        have_desc <= 1'b1;
        held_desc <= s_desc_data;
        held_drop <= s_desc_drop;
      end
      if (data_accept && s_axis_tlast)
        frame_done <= 1'b1;
      if (overflow_now)
        frame_overflow <= 1'b1;

      if (packet_complete) begin
        have_desc <= 1'b0;
        frame_done <= 1'b0;
        frame_overflow <= 1'b0;
        frame_words <= '0;
        if (commit_packet) begin
          write_ptr <= next_write_ptr;
          frame_start <= next_write_ptr;
        end else begin
          write_ptr <= frame_start;
          drop_fifo_full <= overflow_now || (!effective_drop && desc_full);
          drop_filtered <= !overflow_now && effective_drop;
        end
      end else if (write_data) begin
        write_ptr <= next_write_ptr;
        frame_words <= completed_words;
      end
    end
  end
endmodule
