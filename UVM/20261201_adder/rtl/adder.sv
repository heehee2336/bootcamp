module adder (
  input logic clk,
  input logic rst_n,
  input logic [7:0] a,
  input logic [7:0] b,
  output logic [7:0] result
  );

  always_ff @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
      result <= 8'h0;
    end else begin
      result <= a + b;
    end
  end

endmodule
