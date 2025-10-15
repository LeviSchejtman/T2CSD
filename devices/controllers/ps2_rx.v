
// ps2_rx: receptor PS/2 — amostra no flanco de descida do ps2_clk
// Gera: data_o (8 bits) e valid_o (pulso 1 ciclo) quando um byte chega.
// Usa debounce simples nas linhas PS/2 para mitigar ruído.
module ps2_rx
(
	input  wire clk_i,          // clock de sistema (ex.: 50/100 MHz)
	input  wire rstn_i,         // reset ativo em 0

	// linhas físicas PS/2
	input  wire ps2_clk_i,
	input  wire ps2_data_i,

	// saídas
	output reg  [7:0] data_o,
	output reg        valid_o,
	output reg        parity_err_o
);
	parameter integer DEBOUNCE_BITS = 12; // ~2^12 ciclos estáveis p/ aceitar transição

	// Debounce de clock e data
	wire ps2_clk_db;
	wire ps2_data_db;
	debounce #(.CNTR_BITS(DEBOUNCE_BITS)) db_clk (.clk_i(clk_i), .rstn_i(rstn_i), .d_i(ps2_clk_i),  .q_o(ps2_clk_db));
	debounce #(.CNTR_BITS(DEBOUNCE_BITS)) db_dat (.clk_i(clk_i), .rstn_i(rstn_i), .d_i(ps2_data_i), .q_o(ps2_data_db));

	// Sincronizadores
	reg [2:0] c_sync, d_sync;
	always @(posedge clk_i or negedge rstn_i) begin
		if (!rstn_i) begin
			c_sync <= 3'b111;
			d_sync <= 3'b111;
		end else begin
			c_sync <= {c_sync[1:0], ps2_clk_db};
			d_sync <= {d_sync[1:0], ps2_data_db};
		end
	end

	wire ps2_clk_fall = (c_sync[2:1] == 2'b10);
	wire d_bit        = d_sync[2];

	// Máquina de recepção
	reg        receiving;
	reg [3:0]  bitcnt;      // 0..10  (start, d0..d7, parity, stop)
	reg [7:0]  byte_r;
	reg        parity_acc;  // acumula paridade ímpar

	always @(posedge clk_i or negedge rstn_i) begin
		if (!rstn_i) begin
			receiving    <= 1'b0;
			bitcnt       <= 4'd0;
			byte_r       <= 8'h00;
			parity_acc   <= 1'b1; // paridade ímpar inicial
			data_o       <= 8'h00;
			valid_o      <= 1'b0;
			parity_err_o <= 1'b0;
		end else begin
			valid_o <= 1'b0; // pulso de 1 ciclo

			if (ps2_clk_fall) begin
				if (!receiving) begin
					// start bit (0)
					if (d_bit == 1'b0) begin
						receiving  <= 1'b1;
						bitcnt     <= 4'd0;
						parity_acc <= 1'b1; // odd parity base
					end
				end else begin
					bitcnt <= bitcnt + 4'd1;
					case (bitcnt)
						4'd0: ; // (já capturado start=0)
						4'd1: begin byte_r[0] <= d_bit; parity_acc <= parity_acc ^ d_bit; end
						4'd2: begin byte_r[1] <= d_bit; parity_acc <= parity_acc ^ d_bit; end
						4'd3: begin byte_r[2] <= d_bit; parity_acc <= parity_acc ^ d_bit; end
						4'd4: begin byte_r[3] <= d_bit; parity_acc <= parity_acc ^ d_bit; end
						4'd5: begin byte_r[4] <= d_bit; parity_acc <= parity_acc ^ d_bit; end
						4'd6: begin byte_r[5] <= d_bit; parity_acc <= parity_acc ^ d_bit; end
						4'd7: begin byte_r[6] <= d_bit; parity_acc <= parity_acc ^ d_bit; end
						4'd8: begin byte_r[7] <= d_bit; parity_acc <= parity_acc ^ d_bit; end
						4'd9: begin // parity (odd)
							parity_err_o <= (parity_acc != d_bit); // deve ser igual p/ odd
						end
						4'd10: begin // stop (1)
							receiving <= 1'b0;
							data_o    <= byte_r;
							valid_o   <= 1'b1;
						end
						default: ;
					endcase
				end
			end
		end
	end

endmodule
