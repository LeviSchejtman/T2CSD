
// debounce: filtro digital de glitches/metastabilidade
// Saída troca de estado apenas após 'CNTR_BITS' ciclos estáveis.
module debounce
#(parameter integer CNTR_BITS = 12)
(
	input  wire clk_i,
	input  wire rstn_i,
	input  wire d_i,
	output reg  q_o
);
	reg [CNTR_BITS-1:0] cnt;
	reg d_sync;

	always @(posedge clk_i or negedge rstn_i) begin
		if (!rstn_i) begin
			d_sync <= 1'b0;
			q_o    <= 1'b0;
			cnt    <= {CNTR_BITS{1'b0}};
		end else begin
			// 1-flop sync + integrador
			if (d_i != d_sync) begin
				d_sync <= d_i;
				cnt    <= {CNTR_BITS{1'b0}};
			end else if (cnt != {CNTR_BITS{1'b1}}) begin
				cnt <= cnt + {{CNTR_BITS-1{1'b0}}, 1'b1};
			end else begin
				q_o <= d_sync;
			end
		end
	end
endmodule
