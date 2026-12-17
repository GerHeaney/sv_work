module pkt_rx_framer_tb;
  logic clk = 0;
  logic rst_n = 0;
  logic [15:0] mtu = 8;
  logic s_valid = 0, s_ready, s_last = 0;
  logic [31:0] s_data = 0;
  logic [3:0] s_keep = 0;
  logic [1:0] s_user = 0;
  logic m_valid, m_ready = 1, m_last;
  logic [31:0] m_data;
  logic [3:0] m_keep, m_user;
  logic [40:0] expected [0:31];
  int written = 0, read_count = 0;

  always #5 clk = ~clk;

  pkt_rx_framer dut (
    .clk(clk), .rst_n(rst_n), .mtu(mtu),
    .s_axis_tvalid(s_valid), .s_axis_tready(s_ready),
    .s_axis_tdata(s_data), .s_axis_tkeep(s_keep),
    .s_axis_tlast(s_last), .s_axis_tuser(s_user),
    .m_axis_tvalid(m_valid), .m_axis_tready(m_ready),
    .m_axis_tdata(m_data), .m_axis_tkeep(m_keep),
    .m_axis_tlast(m_last), .m_axis_tuser(m_user)
  );

  always @(posedge clk) begin
    if (rst_n && m_valid && m_ready) begin
      if (read_count >= written ||
          {m_data, m_keep, m_last, m_user} !== expected[read_count])
        $fatal(1, "unexpected output %0d: %h", read_count,
               {m_data, m_keep, m_last, m_user});
      read_count = read_count + 1;
    end
  end

  task automatic expect_beat(input logic [31:0] data,
                             input logic [3:0] keep,
                             input logic last,
                             input logic [3:0] user_bits);
    expected[written] = {data, keep, last, user_bits};
    written = written + 1;
  endtask

  task automatic send(input logic [31:0] data,
                      input logic [3:0] keep,
                      input logic last,
                      input logic [1:0] user_bits);
    @(negedge clk);
    s_valid = 1;
    s_data = data;
    s_keep = keep;
    s_last = last;
    s_user = user_bits;
    do @(posedge clk); while (!s_ready);
    @(negedge clk);
    s_valid = 0;
  endtask

  initial begin
    repeat (3) @(negedge clk);
    rst_n = 1;

    // Exactly MTU, with an upstream CRC error on the first beat.
    expect_beat(32'h1, 4'hf, 0, 4'b0011);
    expect_beat(32'h2, 4'hf, 1, 4'b0010);
    send(32'h1, 4'hf, 0, 2'b11);
    send(32'h2, 4'hf, 1, 2'b00);

    // Oversize packets continue to be accepted and are marked at the end.
    expect_beat(32'h3, 4'hf, 0, 4'b0001);
    expect_beat(32'h4, 4'hf, 0, 4'b0000);
    expect_beat(32'h5, 4'h1, 1, 4'b0100);
    send(32'h3, 4'hf, 0, 2'b01);
    mtu = 4;
    send(32'h4, 4'hf, 0, 2'b00);
    send(32'h5, 4'h1, 1, 2'b00);
    mtu = 8;

    expect_beat(32'h6, 4'h5, 1, 4'b1001);
    send(32'h6, 4'h5, 1, 2'b01);
    expect_beat(32'h7, 4'hf, 1, 4'b1001);
    send(32'h7, 4'hf, 1, 2'b00);
    expect_beat(32'hb, 4'h3, 0, 4'b1001);
    expect_beat(32'hc, 4'h1, 1, 4'b1000);
    send(32'hb, 4'h3, 0, 2'b01);
    send(32'hc, 4'h1, 1, 2'b00);

    // An unexpected SOP terminates the prior frame before the new one.
    expect_beat(32'h8, 4'hf, 0, 4'b0001);
    expect_beat(32'h0, 4'h0, 1, 4'b1000);
    expect_beat(32'h9, 4'h3, 1, 4'b0001);
    send(32'h8, 4'hf, 0, 2'b01);
    send(32'h9, 4'h3, 1, 2'b01);

    // The output must remain stable while stalled.
    @(negedge clk);
    m_ready = 0;
    expect_beat(32'ha, 4'hf, 1, 4'b0001);
    send(32'ha, 4'hf, 1, 2'b01);
    repeat (3) begin
      @(posedge clk);
      if (!m_valid || {m_data, m_keep, m_last, m_user} !==
                      {32'ha, 4'hf, 1'b1, 4'b0001})
        $fatal(1, "output changed under backpressure");
    end
    @(negedge clk);
    m_ready = 1;
    repeat (3) @(negedge clk);
    if (read_count != written)
      $fatal(1, "missing outputs: %0d of %0d", read_count, written);
    $display("pkt_rx_framer_tb PASS");
    $finish;
  end

  initial begin
    #10000;
    $fatal(1, "test timed out: sent %0d, received %0d, s_valid=%b s_ready=%b s_user=%b m_valid=%b m_ready=%b",
           written, read_count, s_valid, s_ready, s_user, m_valid, m_ready);
  end
endmodule
