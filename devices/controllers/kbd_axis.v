
// kbd_axis: periférico do teclado — AXI-Stream MASTER (8 bits)
// Internamente instancia ps2_rx (que usa debounce).
// Top-level deve instanciar: if_axis  (SLAVE) e kbd_axis (MASTER).
module kbd_axis
(
	// PS/2 pinos físicos
	input  wire ps2_clk_i,
	input  wire ps2_data_i,

	// AXI stream
	input  wire axis_aclk_i,
	input  wire axis_aresetn_i,
	input  wire m_axis_tready_i,
	output wire m_axis_tvalid_o,
	output wire [7:0] m_axis_tdata_o
);

	// Receiver de PS/2 (usa debounce)
	wire [7:0] kbd_byte;
	wire       kbd_valid;
	wire       kbd_perr;

	ps2_rx #(.DEBOUNCE_BITS(12)) u_rx (
		.clk_i(axis_aclk_i),
		.rstn_i(axis_aresetn_i),
		.ps2_clk_i(ps2_clk_i),
		.ps2_data_i(ps2_data_i),
		.data_o(kbd_byte),
		.valid_o(kbd_valid),
		.parity_err_o(kbd_perr)
	);

	// Buffer simples (1 byte). Se ocupado, bytes extras são descartados.
	reg  [7:0] data_reg;
	reg        tvalid;

	assign m_axis_tdata_o  = data_reg;
	assign m_axis_tvalid_o = tvalid;

	always @(posedge axis_aclk_i or negedge axis_aresetn_i) begin
		if (!axis_aresetn_i) begin
			data_reg <= 8'h00;
			tvalid   <= 1'b0;
		end else begin
			// Aceitação pelo consumidor
			if (tvalid && m_axis_tready_i)
				tvalid <= 1'b0;

			// Novo byte do PS/2
			if (kbd_valid && !tvalid) begin
				// Opcional: descartar se paridade ruim
				if (!kbd_perr) begin
					data_reg <= kbd_byte;
					tvalid   <= 1'b1;
				end
			end
		end
	end
endmodule
