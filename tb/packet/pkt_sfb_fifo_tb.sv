module pkt_sfb_fifo_tb;
  logic clk = 0, rst_n = 0;
  logic s_valid = 0, s_ready, s_last = 0;
  logic [31:0] s_data = 0;
  logic [3:0] s_keep = 0, s_user = 0;
  logic s_desc_valid = 0, s_desc_ready, s_desc_drop = 0;
  logic [15:0] s_desc_data = 0;
  logic m_valid, m_ready = 1, m_last;
  logic [31:0] m_data;
  logic [3:0] m_keep, m_user;
  logic m_desc_valid, m_desc_ready = 1;
  logic [15:0] m_desc_data;
  logic drop_full, drop_filtered;
  logic [15:0] drop_desc;
  logic [40:0] expected_data [0:1023];
  logic [15:0] expected_desc [0:255];
  integer data_written = 0, data_read = 0;
  integer desc_written = 0, desc_read = 0;
  integer full_drops = 0, filtered_drops = 0;
  logic was_stalled = 0, desc_was_stalled = 0;
  logic [40:0] stalled_data;
  logic [15:0] stalled_desc;
  logic check_contiguous = 0, output_started = 0;
  integer contiguous_target = 0;

  always #5 clk = ~clk;
  pkt_sfb_fifo #(.DATA_DEPTH(8), .DESC_DEPTH(4), .DESC_WIDTH(16)) dut (
    .clk(clk), .rst_n(rst_n),
    .s_axis_tvalid(s_valid), .s_axis_tready(s_ready),
    .s_axis_tdata(s_data), .s_axis_tkeep(s_keep),
    .s_axis_tlast(s_last), .s_axis_tuser(s_user),
    .s_desc_valid(s_desc_valid), .s_desc_ready(s_desc_ready),
    .s_desc_data(s_desc_data), .s_desc_drop(s_desc_drop),
    .m_axis_tvalid(m_valid), .m_axis_tready(m_ready),
    .m_axis_tdata(m_data), .m_axis_tkeep(m_keep),
    .m_axis_tlast(m_last), .m_axis_tuser(m_user),
    .m_desc_valid(m_desc_valid), .m_desc_ready(m_desc_ready),
    .m_desc_data(m_desc_data), .drop_fifo_full(drop_full),
    .drop_filtered(drop_filtered), .drop_desc_data(drop_desc)
  );

  always @(posedge clk) begin
    if (!rst_n) begin
      was_stalled = 0;
      desc_was_stalled = 0;
    end else begin
      if (was_stalled &&
          (!m_valid || {m_data, m_keep, m_last, m_user} !== stalled_data))
        $fatal(1, "data output changed while stalled");
      if (desc_was_stalled && (!m_desc_valid || m_desc_data !== stalled_desc))
        $fatal(1, "descriptor output changed while stalled");
      was_stalled = m_valid && !m_ready;
      stalled_data = {m_data, m_keep, m_last, m_user};
      desc_was_stalled = m_desc_valid && !m_desc_ready;
      stalled_desc = m_desc_data;
      if (m_valid && m_ready) begin
        if (data_read >= data_written ||
            {m_data, m_keep, m_last, m_user} !== expected_data[data_read])
          $fatal(1, "wrong data output at beat %0d: %h", data_read,
                 {m_data, m_keep, m_last, m_user});
        data_read = data_read + 1;
        if (check_contiguous) output_started = 1;
      end else if (check_contiguous && output_started &&
                   data_read < contiguous_target)
        $fatal(1, "bubble between queued committed packet beats");
      if (m_desc_valid && m_desc_ready) begin
        if (desc_read >= desc_written || m_desc_data !== expected_desc[desc_read])
          $fatal(1, "wrong descriptor at %0d: %h", desc_read, m_desc_data);
        desc_read = desc_read + 1;
      end
      if (drop_full) begin
        case (full_drops)
          0: if (drop_desc !== 16'd30) $fatal(1, "wrong first full-drop descriptor");
          1: if (drop_desc !== 16'd33) $fatal(1, "wrong second full-drop descriptor");
          2: if (drop_desc !== 16'd44) $fatal(1, "wrong third full-drop descriptor");
          default: $fatal(1, "unexpected full drop");
        endcase
        full_drops = full_drops + 1;
      end
      if (drop_filtered) begin
        case (filtered_drops)
          0: if (drop_desc !== 16'd59) $fatal(1, "wrong early filter descriptor");
          1: if (drop_desc !== 16'd61) $fatal(1, "wrong filter descriptor");
          2: if (drop_desc !== 16'd90) $fatal(1, "wrong back-to-back descriptor");
          3: if (drop_desc !== 16'd91) $fatal(1, "wrong back-to-back descriptor");
          default: $fatal(1, "unexpected filtered drop");
        endcase
        filtered_drops = filtered_drops + 1;
      end
      if (drop_full && drop_filtered) $fatal(1, "multiple drop reasons");
    end
  end

  task automatic expect_packet(input integer id, input integer beats);
    integer n;
    logic [31:0] data;
    logic [3:0] user_bits;
    begin
      expected_desc[desc_written] = id;
      desc_written = desc_written + 1;
      for (n = 0; n < beats; n = n + 1) begin
        data = (id << 16) | n;
        user_bits = n == 0 ? 4'b0001 : 4'b0000;
        expected_data[data_written] =
          {data, (n == beats-1 ? 4'h3 : 4'hf), (n == beats-1), user_bits};
        data_written = data_written + 1;
      end
    end
  endtask

  // desc_beat=-1 sends it after the packet; -2 omits it.
  task automatic send_packet(input integer id, input integer beats,
                             input integer desc_beat, input logic drop);
    integer n;
    begin
      for (n = 0; n < beats; n = n + 1) begin
        @(negedge clk);
        s_valid = 1;
        s_data = (id << 16) | n;
        s_keep = n == beats-1 ? 4'h3 : 4'hf;
        s_last = n == beats-1;
        s_user = n == 0 ? 4'b0001 : 4'b0000;
        s_desc_valid = n == desc_beat;
        s_desc_data = id;
        s_desc_drop = drop;
        do @(posedge clk); while (!s_ready);
        if (s_desc_valid && !s_desc_ready)
          $fatal(1, "test descriptor was not accepted with data");
      end
      @(negedge clk);
      s_valid = 0;
      s_desc_valid = 0;
      if (desc_beat == -1) begin
        s_desc_valid = 1;
        s_desc_data = id;
        s_desc_drop = drop;
        do @(posedge clk); while (!s_desc_ready);
        @(negedge clk);
        s_desc_valid = 0;
      end
    end
  endtask

  task automatic wait_outputs;
    begin
      while (data_read != data_written || desc_read != desc_written)
        @(negedge clk);
      repeat (3) @(negedge clk);
    end
  endtask

  initial begin : tests
    integer n;
    repeat (3) @(negedge clk);
    rst_n = 1;

    // Descriptors may arrive before, with, or after the final beat.
    expect_packet(1, 3);
    send_packet(1, 3, 0, 0);
    expect_packet(2, 2);
    send_packet(2, 2, 1, 0);
    expect_packet(3, 2);
    send_packet(3, 2, -1, 0);
    wait_outputs();

    // A late descriptor blocks the following frame without accepting its beat.
    expect_packet(4, 1);
    expect_packet(5, 1);
    @(negedge clk);
    s_valid = 1; s_data = 4 << 16; s_keep = 4'h3;
    s_last = 1; s_user = 1; s_desc_valid = 0;
    @(posedge clk);
    if (!s_ready) $fatal(1, "first packet unexpectedly stalled");
    @(negedge clk);
    s_data = 5 << 16;
    repeat (3) begin
      @(posedge clk);
      if (s_ready) $fatal(1, "next packet accepted before prior descriptor");
      @(negedge clk);
    end
    s_desc_valid = 1; s_desc_data = 4; s_desc_drop = 0;
    @(posedge clk);
    if (s_ready || !s_desc_ready) $fatal(1, "late descriptor handshake failed");
    @(negedge clk);
    s_desc_data = 5;
    @(posedge clk);
    if (!s_ready || !s_desc_ready) $fatal(1, "next packet did not resume");
    @(negedge clk);
    s_valid = 0; s_desc_valid = 0;
    wait_outputs();

    expect_packet(6, 1);
    @(negedge clk);
    s_desc_valid = 1; s_desc_data = 6; s_desc_drop = 0;
    @(posedge clk);
    if (!s_desc_ready) $fatal(1, "early descriptor was not accepted");
    @(negedge clk);
    s_desc_valid = 0;
    send_packet(6, 1, -2, 0);
    wait_outputs();

    // More than one wrap of the data and descriptor pointers.
    for (n = 10; n < 24; n = n + 1) begin
      expect_packet(n, 1);
      send_packet(n, 1, 0, 0);
    end
    wait_outputs();

    // A packet larger than data RAM is drained and rolled back.
    send_packet(30, 9, 8, 0);
    repeat (2) @(negedge clk);
    if (full_drops != 1 || filtered_drops != 0)
      $fatal(1, "data-full drop not reported once");
    expect_packet(29, 8);
    send_packet(29, 8, 7, 0);
    wait_outputs();
    if (full_drops != 1) $fatal(1, "exact-capacity packet was dropped");
    expect_packet(31, 2);
    send_packet(31, 2, 1, 0);
    wait_outputs();

    // Full data RAM while an older committed packet is stalled.
    m_ready = 0;
    expect_packet(32, 6);
    send_packet(32, 6, 5, 0);
    send_packet(33, 4, 3, 0);
    repeat (2) @(negedge clk);
    if (full_drops != 2) $fatal(1, "full FIFO did not drop newer packet");
    m_ready = 1;
    wait_outputs();

    // Descriptor queue full drops an otherwise valid packet.
    m_desc_ready = 0;
    for (n = 40; n < 44; n = n + 1) begin
      expect_packet(n, 1);
      send_packet(n, 1, 0, 0);
    end
    send_packet(44, 1, 0, 0);
    repeat (2) @(negedge clk);
    if (full_drops != 3) $fatal(1, "descriptor-full drop not reported");
    m_desc_ready = 1;
    wait_outputs();

    // Full descriptor queue supports a simultaneous pop and commit.
    m_desc_ready = 0;
    for (n = 50; n < 54; n = n + 1) begin
      expect_packet(n, 1);
      send_packet(n, 1, 0, 0);
    end
    expect_packet(54, 1);
    @(negedge clk);
    s_valid = 1;
    s_data = 54 << 16;
    s_keep = 4'h3;
    s_last = 1;
    s_user = 4'b0001;
    s_desc_valid = 1;
    s_desc_data = 54;
    s_desc_drop = 0;
    m_desc_ready = 1;
    @(posedge clk);
    if (!s_ready || !s_desc_ready) $fatal(1, "simultaneous commit stalled");
    @(negedge clk);
    s_valid = 0;
    s_desc_valid = 0;
    wait_outputs();
    if (full_drops != 3) $fatal(1, "incorrect full drop on simultaneous pop");

    // An early filter verdict drains even frames larger than the RAM.
    send_packet(59, 20, 0, 1);
    repeat (2) @(negedge clk);
    if (filtered_drops != 1 || full_drops != 3)
      $fatal(1, "early filtered frame was not drained");

    // Filter rollback must not insert bubbles between committed packets.
    m_ready = 0;
    expect_packet(60, 2);
    send_packet(60, 2, 1, 0);
    send_packet(61, 3, 2, 1);
    expect_packet(62, 2);
    send_packet(62, 2, 1, 0);
    repeat (2) @(negedge clk);
    if (filtered_drops != 2 || full_drops != 3)
      $fatal(1, "filtered drop not reported once");
    contiguous_target = data_written;
    output_started = 0;
    check_contiguous = 1;
    m_ready = 1;
    wait_outputs();
    check_contiguous = 0;

    // Drop telemetry remains paired with consecutive descriptors.
    for (n = 90; n < 92; n = n + 1) begin
      @(negedge clk);
      s_valid = 1; s_data = n << 16; s_keep = 4'h3;
      s_last = 1; s_user = 1;
      s_desc_valid = 1; s_desc_data = n; s_desc_drop = 1;
      @(posedge clk);
      if (!s_ready || !s_desc_ready) $fatal(1, "back-to-back drop stalled");
    end
    @(negedge clk);
    s_valid = 0; s_desc_valid = 0;
    repeat (3) @(negedge clk);
    if (filtered_drops != 4) $fatal(1, "missing back-to-back drops");

    // Reset must discard a partially written, uncommitted packet.
    @(negedge clk);
    s_valid = 1; s_data = 32'hdeadbeef; s_keep = 4'hf;
    s_last = 0; s_user = 1;
    s_desc_valid = 1; s_desc_data = 70; s_desc_drop = 0;
    @(posedge clk);
    if (!s_ready || !s_desc_ready) $fatal(1, "partial input stalled");
    @(negedge clk);
    s_valid = 0; s_desc_valid = 0; rst_n = 0;
    repeat (3) @(negedge clk);
    rst_n = 1;
    expect_packet(71, 2);
    send_packet(71, 2, 1, 0);
    wait_outputs();

    if (full_drops != 3 || filtered_drops != 4)
      $fatal(1, "unexpected final drop counts");
    $display("pkt_sfb_fifo_tb PASS");
    $finish;
  end

  initial begin
    #100000;
    $fatal(1, "test timed out");
  end
endmodule
