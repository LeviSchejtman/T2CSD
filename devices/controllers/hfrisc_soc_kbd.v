module basic_soc_kbd
(
  input  wire clk_i,
  input  wire rst_i,
  output wire uart_tx,
  input  wire uart_rx,
  output wire [7:0] leds_o,
  input  wire PS2_CLK,
  input  wire PS2_DATA
);
  parameter [31:0] address_width = 15;

  // clock ~50MHz a partir de 100MHz (estilo do prof)
  reg clock;
  always @(posedge clk_i or posedge rst_i) begin
    if (rst_i) clock<=1'b0; else clock<=~clock;
  end

  // reset sync
  reg rff1, reset;
  always @(posedge clock or posedge rst_i) begin
    if (rst_i) begin rff1<=1'b1; reset<=1'b1; end
    else begin rff1<=1'b0; reset<=rff1; end
  end
  wire reset_n = ~reset;

  // barramento HF-RISC
  wire [31:0] address, data_read, data_write, data_read_boot, data_read_ram;
  wire [7:0]  ext_irq;
  wire [3:0]  data_we, data_w_n_ram;
  wire        stall = 1'b0;

  // periféricos padrão
  wire        periph, periph_wr; reg periph_dly;
  wire [31:0] data_read_periph, data_read_periph_s, data_write_periph;
  wire        periph_irq;
  wire [15:0] gpioa_in, gpioa_out, gpioa_ddr;
  wire [15:0] gpiob_in, gpiob_out, gpiob_ddr;

  // teclado (AXI externo)
  wire        ext_periph; reg ext_periph_dly;
  wire [31:0] data_read_axis, data_read_axis_s;
  wire        s_axis_tready_s, s_axis_tvalid_s;
  wire [7:0]  s_axis_tdata_s;

  // seleção de memória
  wire boot_enable  = (address[31:28]==4'h0);
  wire ram_enable_n = (address[31:28]==4'h4) ? 1'b0 : 1'b1;
  reg  ram_dly;
  always @(posedge clock or posedge reset) begin
    if (reset) begin ram_dly<=1'b0; periph_dly<=1'b0; ext_periph_dly<=1'b0; end
    else begin ram_dly<=~ram_enable_n; periph_dly<=periph; ext_periph_dly<=ext_periph; end
  end

  assign data_read = (ext_periph|ext_periph_dly) ? data_read_axis :
                     (periph|periph_dly)         ? data_read_periph :
                     (boot_enable & ~ram_dly)    ? data_read_boot   :
                                                   data_read_ram;

  assign data_w_n_ram      = ~data_we;
  assign data_read_periph  = {data_read_periph_s[7:0],data_read_periph_s[15:8],data_read_periph_s[23:16],data_read_periph_s[31:24]};
  assign data_write_periph = {data_write[7:0],data_write[15:8],data_write[23:16],data_write[31:24]};
  assign periph_wr         = (data_we != 4'b0000);
  assign periph            = (address[31:24] == 8'he1);
  assign data_read_axis    = {data_read_axis_s[7:0],data_read_axis_s[15:8],data_read_axis_s[23:16],data_read_axis_s[31:24]};
  assign ext_irq           = {7'b0000000, periph_irq};

  // UART mapeada em GPIO como no exemplo do prof:
  assign uart_tx    = gpioa_out[2];
  assign gpioa_in[3]= uart_rx;

  // CPU
  processor processor
  (
    .clk_i(clock), .rst_i(reset), .stall_i(stall),
    .addr_o(address), .data_i(data_read),
    .data_o(data_write), .data_w_o(data_we),
    .data_mode_o(/* open */), .extio_in(ext_irq), .extio_out(/* open */)
  );

  // Peripherals
  peripherals peripherals
  (
    .clk_i(clock), .rst_i(reset),
    .addr_i(address), .data_i(data_write_periph), .data_o(data_read_periph_s),
    .sel_i(periph), .wr_i(periph_wr), .irq_o(periph_irq),
    .gpioa_in(gpioa_in), .gpioa_out(gpioa_out), .gpioa_ddr(gpioa_ddr),
    .gpiob_in(gpiob_in), .gpiob_out(gpiob_out), .gpiob_ddr(gpiob_ddr)
  );

  // AXI bridge (SLAVE, mapeado em 0xE4A9_xxxx)
  if_axis u_if_axis
  (
    .addr_i(address), .data_i(data_write_periph), .data_o(data_read_axis_s),
    .data_access_o(ext_periph), .data_w_i(periph_wr),
    .axis_aclk_i(clock), .axis_aresetn_i(reset_n),
    .s_axis_tready_o(s_axis_tready_s),
    .s_axis_tvalid_i(s_axis_tvalid_s),
    .s_axis_tdata_i(s_axis_tdata_s)
  );

  // Teclado (MASTER)
  kbd_axis u_kbd
  (
    .ps2_clk_i(PS2_CLK), .ps2_data_i(PS2_DATA),
    .axis_aclk_i(clock), .axis_aresetn_i(reset_n),
    .m_axis_tready_i(s_axis_tready_s),
    .m_axis_tvalid_o(s_axis_tvalid_s),
    .m_axis_tdata_o(s_axis_tdata_s)
  );

  // ROM de boot
  ram boot_ram
  (
    .clk(clock), .enable(boot_enable),
    .write_byte_enable(4'b0000), .address(address[11:2]),
    .data_write(32'h0), .data_read(data_read_boot)
  );

  // SRAM/BRAM principal
  bram bram_i
  (
    .clk(clock), .addr(address[address_width-1:2]),
    .cs_n(ram_enable_n), .we_n(data_w_n_ram),
    .data_i(data_write), .data_o(data_read_ram)
  );

  // debug nos LEDs (opcional)
  assign leds_o = data_read_axis_s[7:0];
endmodule
