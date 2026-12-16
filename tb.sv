module tb;
  logic [3:0] count = 0;
  initial begin
    repeat (4) begin
      #10 count++;
      $display("t=%0t count=%0d", $time, count);
    end
    $finish;
  end
endmodule
