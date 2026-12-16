module packet_capture #(
  parameter int MAX_PACKET_BYTES = 9216
) (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        in_valid,
  output logic        in_ready,
  input  logic [31:0] in_data,
  input  logic [3:0]  in_keep,
  input  logic        in_sop,
  input  logic        in_eop,
  output logic        out_valid,
  output logic [13:0] packet_length,
  output logic [47:0] destination_mac,
  output logic [47:0] source_mac,
  output logic [15:0] ether_type,
  output logic [3:0]  ip_version,
  output logic [1:0]  packet_status,
  output logic [7:0]  ip_protocol
);
  localparam int PACKET_WORDS = (MAX_PACKET_BYTES + 3) / 4;

  logic [31:0] packet_memory [0:PACKET_WORDS-1];
  logic packet_active;
  logic [$clog2(PACKET_WORDS):0] packet_word_ptr;
  logic [13:0] packet_byte_count;
  logic push;
  logic [2:0] header_word_count;
  logic [15:0] declared_ip_length;

  assign in_ready = (packet_word_ptr < PACKET_WORDS);
  assign push = in_valid && in_ready;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      packet_active <= 1'b0;
      packet_word_ptr <= '0;
      packet_byte_count <= '0;
      out_valid <= 1'b0;
      packet_length <= '0;
      destination_mac <= '0;
      source_mac <= '0;
      ether_type <= '0;
      ip_version <= '0;
      packet_status <= '0;
      ip_protocol <= '0;
      header_word_count <= '0;
      declared_ip_length <= '0;
    end else begin
      out_valid <= 1'b0;
      if (push) begin
        packet_memory[packet_word_ptr] <= in_data;

        if (in_sop) begin
          packet_active <= 1'b1;
          packet_word_ptr <= 1'b1;
          packet_byte_count <= packet_keep_count(in_keep);
          header_word_count <= 1'b1;
          declared_ip_length <= '0;
          packet_status <= 2'b00;
          ip_protocol <= '0;
          destination_mac[47:16] <= {
            in_data[7:0], in_data[15:8],
            in_data[23:16], in_data[31:24]
          };
        end else if (packet_active) begin
          packet_word_ptr <= packet_word_ptr + 1'b1;
          packet_byte_count <= packet_byte_count +
                               packet_keep_count(in_keep);
          if (header_word_count < 6) begin
            header_word_count <= header_word_count + 1'b1;
            case (header_word_count)
            3'd1: begin
              destination_mac[15:0] <= {
                in_data[7:0], in_data[15:8]
              };
              source_mac[47:32] <= {
                in_data[23:16], in_data[31:24]
              };
            end
            3'd2: source_mac[31:0] <= {
              in_data[7:0], in_data[15:8],
              in_data[23:16], in_data[31:24]
            };
            3'd3: begin
              ether_type <= {in_data[7:0], in_data[15:8]};
              ip_version <= in_data[23:20];
              if (in_data[23:20] == 4'h6)
                ip_protocol <= in_data[31:24];
            end
            3'd4: begin
              if (ether_type == 16'h0800)
                declared_ip_length <= {in_data[7:0], in_data[15:8]};
              else if (ether_type == 16'h86DD)
                declared_ip_length <= {in_data[23:16], in_data[31:24]};
            end
            3'd5: begin
              if (ether_type == 16'h86DD)
                ip_protocol <= in_data[7:0];
              else if (ether_type == 16'h0800)
                ip_protocol <= in_data[31:24];
            end
            endcase
          end
        end

        if (in_eop && (packet_active || in_sop)) begin
          packet_active <= 1'b0;
          packet_word_ptr <= '0;
          header_word_count <= '0;
          out_valid <= 1'b1;
          packet_length <= in_sop
                         ? packet_keep_count(in_keep)
                         : packet_byte_count + packet_keep_count(in_keep);
          packet_status <= classify_packet(
            ether_type,
            ip_version,
            declared_ip_length,
            in_sop
              ? packet_keep_count(in_keep)
              : packet_byte_count + packet_keep_count(in_keep)
          );
        end
      end
    end
  end

  function automatic logic [2:0] packet_keep_count(logic [3:0] keep);
    packet_keep_count = keep[0] + keep[1] + keep[2] + keep[3];
  endfunction

  function automatic logic [1:0] classify_packet(
    input logic [15:0] current_type,
    input logic [3:0] current_version,
    input logic [15:0] current_declared_length,
    input logic [13:0] current_packet_length
  );
    if (current_type == 16'h0800) begin
      if (current_version != 4'd4 || current_packet_length < 34 ||
          current_declared_length < 20 ||
          current_declared_length != current_packet_length - 14)
        classify_packet = 2'b11;
      else
        classify_packet = 2'b01;
    end else if (current_type == 16'h86DD) begin
      if (current_version != 4'd6 || current_packet_length < 54 ||
          current_declared_length != current_packet_length - 54)
        classify_packet = 2'b11;
      else
        classify_packet = 2'b10;
    end else begin
      classify_packet = 2'b00;
    end
  endfunction
endmodule
