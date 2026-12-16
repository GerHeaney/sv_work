// 8-bit adder with a 32-entry internal result FIFO.
module adder #(
  parameter int FIFO_DEPTH = 32
) (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       in_valid,
  output logic       in_ready,
  input  logic [7:0] a,
  input  logic [7:0] b,
  output logic       out_valid,
  output logic [8:0] sum
);
  localparam int PTR_WIDTH = $clog2(FIFO_DEPTH);

  logic [8:0] fifo [0:FIFO_DEPTH-1];
  logic [PTR_WIDTH-1:0] rd_ptr, wr_ptr;
  logic [$clog2(FIFO_DEPTH+1)-1:0] count;
  logic push, pop;

  assign in_ready = (count < FIFO_DEPTH);
  assign push = in_valid && in_ready;
  assign pop = (count != 0);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_valid <= 1'b0;
      sum       <= '0;
      rd_ptr    <= '0;
      wr_ptr    <= '0;
      count     <= '0;
    end else begin
      out_valid <= pop;
      if (pop) begin
        sum <= fifo[rd_ptr];
        if (rd_ptr == FIFO_DEPTH - 1) rd_ptr <= '0;
        else rd_ptr <= rd_ptr + 1'b1;
      end

      if (push) begin
        fifo[wr_ptr] <= a + b;
        if (wr_ptr == FIFO_DEPTH - 1) wr_ptr <= '0;
        else wr_ptr <= wr_ptr + 1'b1;
      end

      case ({push, pop})
        2'b10: count <= count + 1'b1;
        2'b01: count <= count - 1'b1;
        default: count <= count;
      endcase

    end
  end
endmodule
