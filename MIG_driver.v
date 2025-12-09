`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2023/09/08 23:04:23
// Design Name: 
// Module Name: MIG_APP_Drive
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module MIG_driver(
    input           i_ui_clk            ,
    input           i_ui_rst            ,
    input			init_calib_complete ,
    output [28:0]	app_addr            ,    
    output [2:0]	app_cmd             ,                        
    output			app_en              ,                    
    output [255:0]	app_wdf_data        ,                    
    output			app_wdf_end         ,                    
    output			app_wdf_wren        ,                
    input [255:0]	app_rd_data         ,                    
    input			app_rd_data_end     ,                        
    input			app_rd_data_valid   ,                    
    input			app_rdy             ,                    
    input			app_wdf_rdy         ,                
    output [31:0]	app_wdf_mask        ,    

    input [1:0]     i_operation_cmd     ,
    input [15:0]    i_operation_len     ,
    input [28:0]    i_operation_addr    ,
    input           i_operation_valid   ,
    output          o_operation_ready   ,

    input [255:0]   i_write_data        ,
    input           i_write_last        ,
    input           i_write_valid       ,

    output [255:0]  o_read_data         ,
    output          o_read_valid                     
);

/***************function**************/

/***************parameter*************/
localparam  P_ST_INIT       = 0 ,
            P_ST_IDLE       = 1 ,
            P_ST_WAIT       = 2 ,
            P_ST_WRITE      = 3 ,
            P_ST_READ       = 4 ,
            P_ST_READ_WAIT  = 5 ;

/***************port******************/             

/***************mechine***************/
reg [7:0]   r_st_current        ;
reg [7:0]   r_st_next           ;
reg [15:0]  r_st_cnt            ;

/***************reg*******************/
reg [28:0]  ro_app_addr         ;
reg [2:0]   ro_app_cmd          ;
reg         ro_app_en           ;
reg         ro_app_wdf_wren     ;
reg [31:0]  ro_app_wdf_mask     ;

reg         ro_operation_ready  ;

reg [255:0] ro_read_data        ;
reg         ro_read_valid       ;

reg [1:0]   ri_operation_cmd    ;
reg [15:0]  ri_operation_len    ;
reg [28:0]  ri_operation_addr   ;

reg         r_operation_active  ;
reg [15:0]  r_write_cnt         ;
reg [15:0]  r_read_cnt          ;
reg [15:0]  r_read_data_cnt     ;
reg [7:0]   r_init              ;

/***************wire******************/
wire            w_operation_active  ;
wire [255:0]    w_write_fifo_dout   ;
wire            w_write_fifo_empty  ;
wire            w_write_fifo_full   ;
wire            w_mig_wvalid        ;
wire            w_mig_rvalid        ;
wire            w_write_fifo_rd_en  ;

/***************component*************/
FIFO_256X512 FIFO_256X512_u0(
    .clk    (i_ui_clk           ),      // input wire clk
    .din    (i_write_data       ),      // input wire [63 : 0] din
    .wr_en  (i_write_valid      ),  // input wire wr_en
    .rd_en  (w_write_fifo_rd_en ),  // input wire rd_en
    .dout   (w_write_fifo_dout  ),    // output wire [63 : 0] dout
    .full   (w_write_fifo_full  ),    // output wire full
    .empty  (w_write_fifo_empty )  // output wire empty
);
/***************assign****************/
assign app_addr             = ro_app_addr                                                       ;
assign app_cmd              = ro_app_cmd                                                        ;
assign app_en               = ro_app_en & app_rdy                                               ;
assign app_wdf_data         = w_write_fifo_dout                                                 ;
assign app_wdf_end          = app_wdf_wren                                                      ; 
assign app_wdf_wren         = ro_app_wdf_wren & app_rdy & app_wdf_rdy                           ;
assign app_wdf_mask         = ro_app_wdf_mask                                                   ;
assign o_operation_ready    = ro_operation_ready                                                ;
assign o_read_data          = ro_read_data                                                      ;
assign o_read_valid         = ro_read_valid                                                     ;
assign w_operation_active   = i_operation_valid & o_operation_ready                             ;
assign w_mig_wvalid         = app_rdy & app_wdf_rdy & app_en & ro_app_wdf_wren & app_cmd == 0   ;
assign w_write_fifo_rd_en   = w_mig_wvalid                                                      ;
assign w_mig_rvalid         = app_rdy & app_en & app_cmd == 1                                   ;
/***************always****************/
always @(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        r_st_current <= P_ST_INIT;
    end
    else begin 
        r_st_current <= r_st_next;
    end
end

always @(*) begin
    case(r_st_current)
        P_ST_INIT       : r_st_next = &r_init ? P_ST_IDLE : P_ST_INIT;
        P_ST_IDLE       : r_st_next = r_operation_active ?
                                      ri_operation_cmd == 0 ? P_ST_WAIT : P_ST_READ
                                      : P_ST_IDLE;
        P_ST_WAIT       : r_st_next = r_st_cnt == 4 ? P_ST_WRITE : P_ST_WAIT;
        P_ST_WRITE      : r_st_next = r_write_cnt == ri_operation_len - 1 & w_mig_wvalid ? P_ST_IDLE : P_ST_WRITE;
        P_ST_READ       : r_st_next = r_read_cnt  == ri_operation_len - 2 & w_mig_rvalid ? P_ST_READ_WAIT: P_ST_READ;
        P_ST_READ_WAIT  : r_st_next = r_read_data_cnt >= ri_operation_len - 2 & app_rd_data_valid ? P_ST_IDLE : P_ST_READ_WAIT;
        default         : r_st_next = P_ST_INIT;
    endcase
end

always @(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        r_init <= 'd0;
    end
    else begin
        r_init <= {r_init[6 :0],init_calib_complete};
    end
end

always @(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        r_st_cnt <= 'd0;
    end
    else if (r_st_current != r_st_next) begin
        r_st_cnt <= 'd0;
    end
    else begin 
        r_st_cnt <= r_st_cnt + 1;
    end
end

always @(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        ri_operation_cmd  <= 'd0;
        ri_operation_len  <= 'd0;
        ri_operation_addr <= 'd0;
    end 
    else if (w_operation_active) begin
        ri_operation_cmd  <= i_operation_cmd ;
        ri_operation_len  <= i_operation_len ;
        ri_operation_addr <= i_operation_addr;
    end 
    else begin
        ri_operation_cmd  <= ri_operation_cmd ;
        ri_operation_len  <= ri_operation_len ;
        ri_operation_addr <= ri_operation_addr;
    end

end

always @(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        r_operation_active <= 'd0;
    end
    else begin 
        r_operation_active <= w_operation_active;
    end
end
 
always @(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        ro_app_cmd <= 'd0;
        ro_app_en  <= 'd0;
    end 
    else if (r_st_current == P_ST_WRITE) begin
        ro_app_cmd <= 'd0;
        ro_app_en  <= 'd1;
    end 
    else if (r_st_current == P_ST_READ) begin
        ro_app_cmd <= 'd1;
        ro_app_en  <= 'd1;
    end 
    else begin
        ro_app_cmd <= 'd0;
        ro_app_en  <= 'd0;
    end
    
end

always @(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        ro_app_addr <= 'd0;
    end
    else if (w_operation_active) begin
        ro_app_addr <= i_operation_addr;
    end
    else if (w_mig_wvalid) begin
        ro_app_addr <= ro_app_addr + 32 ;
    end
    else begin 
        ro_app_addr <= ro_app_addr;
    end
end

always @(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        ro_app_wdf_mask <= 'd0;
    end
    else begin
        ro_app_wdf_mask <= 'd0;
    end
end

always@(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        ro_app_wdf_wren <= 'd0;
    end
    else if (r_st_current == P_ST_WRITE) begin
        ro_app_wdf_wren <= 'd1;
    end
    else begin 
        ro_app_wdf_wren <= 'd0;
    end
end

always @(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        ro_read_data  <= 'd0;
        ro_read_valid <= 'd0;
    end 
    else begin
        ro_read_data  <= app_rd_data;
        ro_read_valid <= app_rd_data_valid;
    end 
end

always @(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        ro_operation_ready <= 'd0;
    end
    else if (w_operation_active) begin
        ro_operation_ready <= 'd0;
    end
    else if (r_st_next == P_ST_IDLE) begin
        ro_operation_ready <= 'd1;
    end
    else begin 
        ro_operation_ready <= ro_operation_ready;
    end
end
 
always @(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        r_write_cnt <= 'd0;
    end
    else if (r_st_current == P_ST_IDLE) begin
        r_write_cnt <= 'd0;
    end
    else if (w_mig_wvalid) begin
        r_write_cnt <= r_write_cnt + 1;
    end
    else begin
        r_write_cnt <= r_write_cnt;
    end
end

always @(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        r_read_cnt <= 'd0;
    end
    else if (r_st_current == P_ST_IDLE) begin
        r_read_cnt <= 'd0;
    end
    else if (w_mig_rvalid) begin
        r_read_cnt <= r_read_cnt + 1;
    end
    else begin 
        r_read_cnt <= r_read_cnt;
    end
end

always@(posedge i_ui_clk,posedge i_ui_rst) begin
    if (i_ui_rst) begin
        r_read_data_cnt <= 'd0;
    end
    else if (r_st_current == P_ST_IDLE) begin
        r_read_data_cnt <= 'd0;
    end
    else if (app_rd_data_valid) begin
        r_read_data_cnt <= r_read_data_cnt + 1;
    end
    else begin 
        r_read_data_cnt <= r_read_data_cnt;
    end
end

endmodule
