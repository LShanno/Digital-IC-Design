`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////

module DDR3_driver(
    input               i_clk_200m_p    ,
    input               i_clk_200m_n    ,
    output [14:0]	    o_ddr3_addr     ,
    output [2:0]	    o_ddr3_ba       ,    
    output			    o_ddr3_cas_n    ,    
    output [0:0]	    o_ddr3_ck_n     ,    
    output [0:0]	    o_ddr3_ck_p     ,        
    output [0:0]	    o_ddr3_cke      ,    
    output			    o_ddr3_ras_n    ,    
    output			    o_ddr3_reset_n  ,    
    output			    o_ddr3_we_n     ,    
    inout [31:0]	    io_ddr3_dq      ,
    inout [3:0]	        io_ddr3_dqs_n   ,    
    inout [3:0]	        io_ddr3_dqs_p   ,    
    output [0:0]	    o_ddr3_cs_n     ,    
    output [3:0]	    o_ddr3_dm       ,
    output [0:0]	    o_ddr3_odt        
);

/***************function**************/

/***************parameter*************/
localparam  P_ST_IDLE       = 0     ,
            P_ST_WRITE      = 1     ,
            P_ST_WRITE_WAIT = 2     ,
            P_ST_WAIT       = 3     ,
            P_ST_READ       = 4     ,
            P_ST_READ_WAIT  = 5     ;

localparam  P_OP_NUM        = 100   ;
/***************port******************/             

/***************mechine***************/
reg [7:0]   r_st_current    ;
reg [7:0]   r_st_next       ;
reg [15:0]  r_st_cnt        ;

/***************reg*******************/
reg [1:0]   r_operation_cmd     ;
reg [15:0]  r_operation_len     ;
reg [28:0]  r_operation_addr    ;
reg         r_operation_valid   ;
reg [255:0] r_write_data        ;
reg         r_write_last        ;
reg         r_wirte_valid       ;
reg [15:0]  r_op_cnt            ;

/***************wire******************/
//wire component连线
wire            w_ui_clk                ;            
wire            w_ui_clk_sync_rst       ;
wire            w_init_calib_complete   ;
wire [28:0]	    w_app_addr              ;       
wire [2:0]	    w_app_cmd               ;       
wire 		    w_app_en                ;
wire [255:0]    w_app_wdf_data          ;   
wire 		    w_app_wdf_end           ;   
wire 		    w_app_wdf_wren          ;   
wire [255:0]    w_app_rd_data           ;   
wire 		    w_app_rd_data_end       ;   
wire 		    w_app_rd_data_valid     ;   
wire 		    w_app_rdy               ;   
wire 		    w_app_wdf_rdy           ;   
wire [31:0]	    w_app_wdf_mask          ; 
 
//wire 输出连线
wire            w_operation_ready       ;

wire [255:0]    w_read_data             ;              
wire            w_read_valid            ;

wire            w_operation_active      ;
/***************component*************/
DDR3_MIG u_DDR3_MIG (
    // Memory interface ports
    .ddr3_addr              (o_ddr3_addr            ),
    .ddr3_ba                (o_ddr3_ba              ),
    .ddr3_cas_n             (o_ddr3_cas_n           ),
    .ddr3_ck_n              (o_ddr3_ck_n            ),
    .ddr3_ck_p              (o_ddr3_ck_p            ),
    .ddr3_cke               (o_ddr3_cke             ),
    .ddr3_ras_n             (o_ddr3_ras_n           ),
    .ddr3_reset_n           (o_ddr3_reset_n         ),
    .ddr3_we_n              (o_ddr3_we_n            ),
    .ddr3_dq                (io_ddr3_dq             ),
    .ddr3_dqs_n             (io_ddr3_dqs_n          ),
    .ddr3_dqs_p             (io_ddr3_dqs_p          ),
	.ddr3_cs_n              (o_ddr3_cs_n            ),
    .ddr3_dm                (o_ddr3_dm              ),
    .ddr3_odt               (o_ddr3_odt             ),
    // Application interface ports
    .init_calib_complete    (w_init_calib_complete  ),//DDR初始化完成
    .app_addr               (w_app_addr             ),
    .app_cmd                (w_app_cmd              ),
    .app_en                 (w_app_en               ),
    .app_wdf_data           (w_app_wdf_data         ),
    .app_wdf_end            (w_app_wdf_end          ),
    .app_wdf_wren           (w_app_wdf_wren         ),
    .app_rd_data            (w_app_rd_data          ),
    .app_rd_data_end        (w_app_rd_data_end      ),
    .app_rd_data_valid      (w_app_rd_data_valid    ),
    .app_rdy                (w_app_rdy              ),
    .app_wdf_rdy            (w_app_wdf_rdy          ),
    .app_wdf_mask           (w_app_wdf_mask         ),//数据掩码
    .app_sr_req             (0                      ),
    .app_ref_req            (0                      ),
    .app_zq_req             (0                      ),
    .app_sr_active          (                       ),
    .app_ref_ack            (                       ),
    .app_zq_ack             (                       ),
    .ui_clk                 (w_ui_clk               ),
    .ui_clk_sync_rst        (w_ui_clk_sync_rst      ),
    // System Clock Ports
    .sys_clk_p              (i_clk_200m_p           ),
    .sys_clk_n              (i_clk_200m_n           ),
    .sys_rst                (0                      ) 
);

MIG_driver MIG_driver_u0(
    .i_ui_clk               (w_ui_clk               ),
    .i_ui_rst               (w_ui_clk_sync_rst      ),
    .init_calib_complete    (w_init_calib_complete  ),
    .app_addr               (w_app_addr             ),    
    .app_cmd                (w_app_cmd              ),                        
    .app_en                 (w_app_en               ),                    
    .app_wdf_data           (w_app_wdf_data         ),                    
    .app_wdf_end            (w_app_wdf_end          ),                    
    .app_wdf_wren           (w_app_wdf_wren         ),                
    .app_rd_data            (w_app_rd_data          ),                    
    .app_rd_data_end        (w_app_rd_data_end      ),                        
    .app_rd_data_valid      (w_app_rd_data_valid    ),                    
    .app_rdy                (w_app_rdy              ),                    
    .app_wdf_rdy            (w_app_wdf_rdy          ),                
    .app_wdf_mask           (w_app_wdf_mask         ),    

    .i_operation_cmd        (r_operation_cmd        ),
    .i_operation_len        (r_operation_len        ),
    .i_operation_addr       (r_operation_addr       ),
    .i_operation_valid      (r_operation_valid      ),
    .o_operation_ready      (w_operation_ready      ),
               
    .i_write_data           (r_write_data           ),
    .i_write_last           (r_write_last           ),
    .i_write_valid          (r_wirte_valid          ),

    .o_read_data            (w_read_data            ),
    .o_read_valid           (w_read_valid           )             
);
/***************assign****************/
assign w_operation_active = r_operation_valid & w_operation_ready;
/***************always****************/
//状态机
always @(posedge ui_clk,posedge ui_clk_sync_rst) begin
    if (ui_clk_sync_rst) begin
        r_st_current <= P_ST_IDLE;
    end
    else begin
        r_st_current <= r_st_next;
    end
end

always @(*) begin
    case(r_st_current)
        P_ST_IDLE       : r_st_next = w_operation_ready ? P_ST_WRITE : P_ST_IDLE  ;
        P_ST_WRITE      : r_st_next = r_write_data == P_OP_NUM - 1   ? P_ST_WRITE_WAIT  : P_ST_WRITE ;
        P_ST_WRITE_WAIT : r_st_next = w_operation_ready ? P_ST_READ  : P_ST_WRITE_WAIT ; 
        P_ST_READ       : r_st_next = r_st_cnt == P_OP_NUM           ? P_ST_READ_WAIT  : P_ST_READ  ;
        P_ST_READ_WAIT  : r_st_next = w_operation_ready ? P_ST_IDLE  : P_ST_READ_WAIT   ;
        default         : r_st_next = P_ST_IDLE ;
    endcase 
end

always @(posedge ui_clk,posedge ui_clk_sync_rst) begin
    if (ui_clk_sync_rst) begin
        r_st_cnt <= 'd0;
    end
    else if (r_st_current != r_st_next) begin
        r_st_cnt <= 'd0;
    end
    else begin
        r_st_cnt <= r_st_cnt + 1;
    end
end

always @(posedge ui_clk,posedge ui_clk_sync_rst) begin
    if (ui_clk_sync_rst) begin
        r_operation_cmd   <= 'd0;
        r_operation_len   <= 'd0;
        r_operation_addr  <= 'd0;
        r_operation_valid <= 'd0;
    end 
    else if (r_st_current == P_ST_WRITE && r_st_cnt == 0) begin
        r_operation_cmd   <= 'd0;
        r_operation_len   <= P_OP_NUM;
        r_operation_addr  <= 'd0;
        r_operation_valid <= 'd1;
    end 
    else if (r_st_current == P_ST_READ && r_st_cnt == 0) begin 
        r_operation_cmd   <= 'd1;
        r_operation_len   <= P_OP_NUM;
        r_operation_addr  <= 'd0;
        r_operation_valid <= 'd1;
    end 
    else begin
        r_operation_cmd   <= 'd0;
        r_operation_len   <= 'd0;
        r_operation_addr  <= 'd0;
        r_operation_valid <= 'd0;
    end
end

always @(posedge ui_clk,posedge ui_clk_sync_rst) begin
    if (ui_clk_sync_rst) begin
        r_wirte_valid <= 'd0;
    end
    else if (r_write_data == P_OP_NUM - 1) begin
        r_wirte_valid <= 'd0;
    end
    else if (w_operation_active && r_operation_cmd == 0) begin
        r_wirte_valid <= 'd1;
    end
    else begin
        r_wirte_valid <= r_wirte_valid;
    end
end

always @(posedge ui_clk,posedge ui_clk_sync_rst) begin
    if (ui_clk_sync_rst) begin
        r_write_last <= 'd0;
    end
    else if (r_write_data == P_OP_NUM - 2 && r_operation_cmd == 0) begin
        r_write_last <= 'd1;
    end
    else begin
        r_write_last <= 'd0;
    end
end

always@(posedge ui_clk,posedge ui_clk_sync_rst) begin
    if (ui_clk_sync_rst) begin
        r_write_data <= 'd0;
    end
    else if (r_write_data == P_OP_NUM - 1) begin
        r_write_data <= 'd0;
    end
    else if (r_wirte_valid) begin
        r_write_data <= r_write_data + 1;
    end
    else begin
        r_write_data <= r_write_data;
    end
end

endmodule
