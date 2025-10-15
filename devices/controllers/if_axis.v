
// if_axis: controlador AXI (interface SLAVE) — EXEMPLO DO PROFESSOR (mantido)
module if_axis
(
	// external CPU interface signals
	input  wire [31:0] addr_i,
	input  wire [31:0] data_i,
	output wire [31:0] data_o,
	output wire        data_access_o,
	input  wire        data_w_i,
	// AXI stream interface signals
	input  wire        axis_aclk_i,
	input  wire        axis_aresetn_i,
	// slave axi stream interface
	output wire        s_axis_tready_o,
	input  wire        s_axis_tvalid_i,
	input  wire [AXIS_DATA_WIDTH - 1:0] s_axis_tdata_i
);

	parameter [31:0] SOC_SEGMENT     = 'he4;
	parameter [31:0] SOC_CLASS       = 'ha9;
	parameter [31:0] AXIS_DATA_WIDTH = 8;

	// AXIS internal signals
	wire        data_access;
	reg  [31:0] data_read_axis;
	reg  [1:0]  s_axis_control;
	wire [15:0] device;

	assign s_axis_tready_o = s_axis_control[0];
	assign device          = addr_i[15:0];
	assign data_access     = addr_i[31:24] == (SOC_SEGMENT) && addr_i[23:16] == (SOC_CLASS) ? 1'b1 : 1'b0;
	assign data_access_o   = data_access;
	assign data_o          = data_read_axis;

	// STATUS: 0xe4a90010 (RO) bits: [0]=TREADY, [1]=TVALID
	// SDATA : 0xe4a90020 (RO) bits: [7:0] data
	always @(posedge axis_aclk_i or negedge axis_aresetn_i) begin
		if (axis_aresetn_i == 1'b0) begin
			data_read_axis    <= 32'h00000000;
			s_axis_control[0] <= 1'b0; // TREADY=0
			s_axis_control[1] <= 1'b0; // TVALID sampled
		end else begin
			if (data_access == 1'b1) begin
				case (device[6:4])
					3'b001: begin // STATUS
						data_read_axis <= {28'h0, 2'b00, s_axis_control[1], s_axis_control[0]};
					end
					3'b010: begin // SDATA
						if (s_axis_control[1] == 1'b1) begin
							data_read_axis <= {24'h0, s_axis_tdata_i};
							s_axis_control[0] <= 1'b1; // pulse TREADY
						end
					end
					default: begin
						data_read_axis <= 32'h00000000;
					end
				endcase
			end
			// Sample TVALID and complete handshake
			s_axis_control[1] <= s_axis_tvalid_i;
			if (s_axis_control[1] == 1'b1 && s_axis_control[0] == 1'b1) begin
				s_axis_control[0] <= 1'b0;
			end
		end
	end

endmodule
