module pkt_parser_tb;
  logic clk = 0, rst_n = 0;
  logic s_valid = 0, s_ready, s_last = 0;
  logic [31:0] s_data = 0;
  logic [3:0] s_keep = 0, s_user = 0;
  logic m_valid, m_ready = 1, m_last;
  logic [31:0] m_data;
  logic [3:0] m_keep, m_user;
  logic desc_valid, desc_ready = 0;
  logic [16:0] length;
  logic [47:0] dst_mac, src_mac;
  logic [15:0] ether_type, src_port, dst_port;
  logic [1:0] vlan_count;
  logic [11:0] outer_vid, inner_vid;
  logic [3:0] ip_version;
  logic [127:0] src_ip, dst_ip;
  logic [7:0] protocol;
  logic [31:0] flow_hash;
  logic flow_valid, checksum_error, malformed, unsupported;
  logic [2:0] ingress_errors;
  logic [7:0] frame [0:255];
  integer frame_len;
  logic [40:0] stream_expected [0:1023];
  integer stream_in = 0, stream_out = 0, descriptors = 0;
  logic [31:0] last_hash;
  logic enforce_throughput = 0;

  always #5 clk = ~clk;
  pkt_parser dut (
    .clk(clk), .rst_n(rst_n),
    .s_axis_tvalid(s_valid), .s_axis_tready(s_ready),
    .s_axis_tdata(s_data), .s_axis_tkeep(s_keep),
    .s_axis_tlast(s_last), .s_axis_tuser(s_user),
    .m_axis_tvalid(m_valid), .m_axis_tready(m_ready),
    .m_axis_tdata(m_data), .m_axis_tkeep(m_keep),
    .m_axis_tlast(m_last), .m_axis_tuser(m_user),
    .desc_valid(desc_valid), .desc_ready(desc_ready), .desc_length(length),
    .desc_dst_mac(dst_mac), .desc_src_mac(src_mac), .desc_ether_type(ether_type),
    .desc_vlan_count(vlan_count), .desc_outer_vid(outer_vid),
    .desc_inner_vid(inner_vid), .desc_ip_version(ip_version),
    .desc_src_ip(src_ip), .desc_dst_ip(dst_ip), .desc_ip_protocol(protocol),
    .desc_src_port(src_port), .desc_dst_port(dst_port),
    .desc_flow_hash(flow_hash), .desc_flow_valid(flow_valid),
    .desc_checksum_error(checksum_error), .desc_malformed(malformed),
    .desc_unsupported(unsupported), .desc_ingress_errors(ingress_errors)
  );

  always @(posedge clk) begin
    if (rst_n) begin
      if (s_valid && s_ready) begin
        stream_expected[stream_in] = {s_data, s_keep, s_last, s_user};
        stream_in = stream_in + 1;
      end
      if (enforce_throughput && s_valid && !s_ready)
        $fatal(1, "unexpected input stall");
      if (m_valid && m_ready) begin
        if (stream_out >= stream_in ||
            {m_data, m_keep, m_last, m_user} !== stream_expected[stream_out])
          $fatal(1, "stream mismatch at beat %0d", stream_out);
        stream_out = stream_out + 1;
      end
      if (desc_valid && desc_ready) begin
        descriptors = descriptors + 1;
        last_hash = flow_hash;
      end
    end
  end

  task automatic ethernet(input integer tags, input logic [15:0] final_type);
    integer n, at;
    begin
      for (n = 0; n < 256; n = n + 1) frame[n] = 0;
      frame[0]=8'h00; frame[1]=8'h11; frame[2]=8'h22;
      frame[3]=8'h33; frame[4]=8'h44; frame[5]=8'h55;
      frame[6]=8'h66; frame[7]=8'h77; frame[8]=8'h88;
      frame[9]=8'h99; frame[10]=8'haa; frame[11]=8'hbb;
      at = 12;
      for (n = 0; n < tags; n = n + 1) begin
        frame[at] = n == 0 ? 8'h88 : 8'h81;
        frame[at+1] = n == 0 ? 8'ha8 : 8'h00;
        frame[at+2] = 0;
        frame[at+3] = n == 0 ? 100 : 200;
        at = at + 4;
      end
      frame[at] = final_type[15:8];
      frame[at+1] = final_type[7:0];
      frame_len = at + 2;
    end
  endtask

  task automatic ipv4(input integer tags, input integer ihl);
    integer at, i, sum, checksum;
    begin
      ethernet(tags, 16'h0800);
      at = frame_len;
      frame[at] = 8'h40 | (ihl / 4);
      frame[at+2] = 0; frame[at+3] = ihl + 8;
      frame[at+8] = 64; frame[at+9] = 17;
      frame[at+12]=192; frame[at+13]=0; frame[at+14]=2; frame[at+15]=1;
      frame[at+16]=198; frame[at+17]=51; frame[at+18]=100; frame[at+19]=2;
      for (i = 20; i < ihl; i = i + 1) frame[at+i] = 1;
      sum = 0;
      for (i = 0; i < ihl; i = i + 2)
        sum = sum + (frame[at+i] << 8) + frame[at+i+1];
      sum = (sum & 16'hffff) + (sum >> 16);
      sum = (sum & 16'hffff) + (sum >> 16);
      checksum = (~sum) & 16'hffff;
      frame[at+10] = checksum >> 8;
      frame[at+11] = checksum;
      frame[at+ihl] = 8'h04; frame[at+ihl+1] = 8'hd2;
      frame[at+ihl+2] = 8'h16; frame[at+ihl+3] = 8'h2e;
      frame[at+ihl+5] = 8;
      frame_len = at + ihl + 8;
    end
  endtask

  task automatic ipv6(input logic [7:0] next_header);
    integer at;
    begin
      ethernet(0, 16'h86dd);
      at = frame_len;
      frame[at] = 8'h60;
      frame[at+5] = 20;
      frame[at+6] = next_header;
      frame[at+7] = 64;
      frame[at+8]=8'h20; frame[at+9]=8'h01;
      frame[at+10]=8'h0d; frame[at+11]=8'hb8; frame[at+23]=1;
      frame[at+24]=8'h20; frame[at+25]=8'h01;
      frame[at+26]=8'h0d; frame[at+27]=8'hb8; frame[at+39]=2;
      frame[at+40]=8'h01; frame[at+41]=8'hbb;
      frame[at+42]=8'hc3; frame[at+43]=8'h50;
      frame_len = at + 60;
    end
  endtask

  task automatic update_ipv4_checksum(input integer at, input integer ihl);
    integer i, sum;
    begin
      frame[at+10] = 0;
      frame[at+11] = 0;
      sum = 0;
      for (i = 0; i < ihl; i = i + 2)
        sum = sum + (frame[at+i] << 8) + frame[at+i+1];
      sum = (sum & 16'hffff) + (sum >> 16);
      sum = (sum & 16'hffff) + (sum >> 16);
      sum = (~sum) & 16'hffff;
      frame[at+10] = sum >> 8;
      frame[at+11] = sum;
    end
  endtask

  task automatic send_frame(input logic [2:0] errors);
    integer offset, lane;
    begin
      for (offset = 0; offset < frame_len; offset = offset + 4) begin
        @(negedge clk);
        s_valid = 1;
        s_data = 0;
        s_keep = 0;
        for (lane = 0; lane < 4; lane = lane + 1)
          if (offset + lane < frame_len) begin
            s_data[lane*8 +: 8] = frame[offset+lane];
            s_keep[lane] = 1;
          end
        s_last = offset + 4 >= frame_len;
        s_user = {s_last ? errors : 3'b000, offset == 0};
        do @(posedge clk); while (!s_ready);
      end
      @(negedge clk);
      s_valid = 0;
    end
  endtask

  task automatic send_two_frames;
    integer packet, offset, lane;
    begin
      for (packet = 0; packet < 2; packet = packet + 1) begin
        for (offset = 0; offset < frame_len; offset = offset + 4) begin
          @(negedge clk);
          s_valid = 1;
          s_data = 0;
          s_keep = 0;
          for (lane = 0; lane < 4; lane = lane + 1)
            if (offset + lane < frame_len) begin
              s_data[lane*8 +: 8] = frame[offset+lane];
              s_keep[lane] = 1;
            end
          s_last = offset + 4 >= frame_len;
          s_user = {3'b000, offset == 0};
          @(posedge clk);
          if (!s_ready) $fatal(1, "back-to-back frame stalled");
        end
      end
      @(negedge clk);
      s_valid = 0;
    end
  endtask

  task automatic send_aborted_frame;
    integer n;
    begin
      for (n = 0; n < 3; n = n + 1) begin
        @(negedge clk);
        s_valid = 1;
        s_data = n == 0 ? 32'h33221100 : 32'h77665544;
        s_keep = n == 2 ? 0 : 4'hf;
        s_last = n == 2;
        s_user = n == 0 ? 4'b0001 : (n == 2 ? 4'b1000 : 4'b0000);
        do @(posedge clk); while (!s_ready);
      end
      @(negedge clk);
      s_valid = 0;
    end
  endtask

  task automatic check_ipv4(input integer tags, input logic expected_flow);
    begin
      wait (desc_valid);
      @(negedge clk);
      if (length !== frame_len || dst_mac !== 48'h001122334455 ||
          src_mac !== 48'h66778899aabb || ether_type !== 16'h0800 ||
          vlan_count !== tags || (tags > 0 && outer_vid !== 100) ||
          (tags > 1 && inner_vid !== 200) || ip_version !== 4 ||
          src_ip !== 128'hc0000201 || dst_ip !== 128'hc6336402 ||
          protocol !== 17 || src_port !== 1234 || dst_port !== 5678 ||
          flow_valid !== expected_flow ||
          (expected_flow && flow_hash !== 32'hf0d1e7ec))
        $fatal(1, "incorrect IPv4 descriptor: hash=%h valid=%b malformed=%b checksum=%b", flow_hash, flow_valid, malformed, checksum_error);
    end
  endtask

  task automatic consume_desc;
    begin
      desc_ready = 1;
      @(negedge clk);
      desc_ready = 0;
    end
  endtask

  initial begin
    repeat (3) @(negedge clk);
    rst_n = 1;
    ipv4(0, 20);
    send_frame(3'b000);
    check_ipv4(0, 1);
    if (malformed || checksum_error || unsupported || ingress_errors)
      $fatal(1, "unexpected IPv4 error");
    consume_desc();

    ipv4(2, 24);
    send_frame(3'b101);
    check_ipv4(2, 1);
    if (malformed || checksum_error || unsupported || ingress_errors != 3'b101)
      $fatal(1, "incorrect VLAN/options or ingress errors");
    consume_desc();

    ipv4(1, 20);
    frame_len = frame_len + 4;
    send_frame(0);
    check_ipv4(1, 1);
    if (malformed || checksum_error) $fatal(1, "Ethernet padding rejected");
    consume_desc();

    ipv4(0, 20);
    frame[14+10] = frame[14+10] ^ 1;
    send_frame(0);
    check_ipv4(0, 0);
    if (!checksum_error || malformed) $fatal(1, "bad checksum not reported");
    consume_desc();

    ipv4(2, 24);
    frame[22+20] = frame[22+20] ^ 1;
    send_frame(0);
    check_ipv4(2, 0);
    if (!checksum_error || malformed)
      $fatal(1, "IPv4 options missing from checksum");
    consume_desc();

    ipv4(0, 20);
    frame[14+6] = 8'h20;
    update_ipv4_checksum(14, 20);
    send_frame(0);
    check_ipv4(0, 0);
    if (!unsupported || malformed || checksum_error)
      $fatal(1, "IPv4 fragment not reported");
    consume_desc();

    ipv4(0, 20);
    frame_len = frame_len - 1;
    send_frame(0);
    wait (desc_valid);
    @(negedge clk);
    if (!malformed || flow_valid) $fatal(1, "truncation not reported");
    consume_desc();

    ipv6(6);
    send_frame(0);
    wait (desc_valid);
    @(negedge clk);
    if (malformed || unsupported || !flow_valid || ip_version != 6 ||
        src_ip !== 128'h20010db8000000000000000000000001 ||
        dst_ip !== 128'h20010db8000000000000000000000002 ||
        src_port != 443 || dst_port != 50000 || flow_hash != 32'h077fc5e1)
      $fatal(1, "incorrect IPv6 descriptor, hash=%h", flow_hash);
    consume_desc();

    ipv6(0);
    send_frame(0);
    wait (desc_valid);
    @(negedge clk);
    if (!unsupported || flow_valid) $fatal(1, "IPv6 extension not reported");
    consume_desc();

    ethernet(3, 16'h0800);
    send_frame(0);
    wait (desc_valid);
    @(negedge clk);
    if (!unsupported || vlan_count != 2 || flow_valid)
      $fatal(1, "third VLAN tag not reported");
    consume_desc();

    send_aborted_frame();
    wait (desc_valid);
    @(negedge clk);
    if (length != 8 || !malformed || ingress_errors != 3'b100 || flow_valid)
      $fatal(1, "framer abort not reported");
    consume_desc();

    // Hold the stream output and verify the buffered beat remains stable.
    ipv4(2, 60);
    fork
      send_frame(0);
      begin : stall_output
        logic [40:0] held;
        @(negedge clk);
        m_ready = 0;
        wait (m_valid);
        @(negedge clk);
        held = {m_data, m_keep, m_last, m_user};
        repeat (4) begin
          @(negedge clk);
          if (!m_valid || {m_data, m_keep, m_last, m_user} !== held)
            $fatal(1, "stream output changed while stalled");
        end
        m_ready = 1;
      end
    join
    check_ipv4(2, 1);
    if (checksum_error || malformed) $fatal(1, "maximum IPv4 IHL failed");
    consume_desc();

    // A held descriptor backpressures the following packet's terminal beat.
    ipv4(0, 20);
    send_frame(0);
    wait (desc_valid);
    fork
      send_frame(0);
      begin
        wait (s_valid && s_last && !s_ready);
        repeat (3) begin
          @(negedge clk);
          if (!desc_valid || flow_hash != 32'hf0d1e7ec)
            $fatal(1, "descriptor changed while stalled");
        end
        desc_ready = 1;
        @(negedge clk);
        desc_ready = 0;
      end
    join
    check_ipv4(0, 1);
    consume_desc();

    // Both output interfaces ready: consecutive frames must not stall.
    desc_ready = 1;
    enforce_throughput = 1;
    ipv4(0, 20);
    send_two_frames();
    @(negedge clk);
    enforce_throughput = 0;
    repeat (3) @(negedge clk);
    if (descriptors != 16 || last_hash != 32'hf0d1e7ec ||
        stream_in != stream_out)
      $fatal(1, "missing output: desc=%0d stream=%0d/%0d", descriptors, stream_out, stream_in);
    $display("pkt_parser_tb PASS");
    $finish;
  end

  initial begin
    #100000;
    $fatal(1, "test timed out");
  end
endmodule
