`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////

module SDRAM_driver #(
    parameter       P_SDRAM_ROW_NUM = 4096  ,
                    P_TIME_INIT     = 20000 ,//10ns
                    P_TIME_TRP      = 2     ,//10ns
                    P_TIME_TRC      = 6     ,//10ns
                    P_TIME_TRSC     = 2     ,//cycle
                    P_TIME_TRCD     = 2     ,
                    P_TIME_CL       = 2     ,
                    P_TIME_TWR      = 2     
)(
    input           i_clk                   ,
    input           i_rst                   ,

    //操作端口  
    input           i_operation_type        ,//操作指令 1-读 0-写
    input [23:0]    i_operation_addr        ,//操作地址-SDRAM中的存储地址 bank+row+col = 2+13+9
    input [9:0]     i_operation_len         ,//操作长度-读写数据的长度
    input           i_operation_valid       ,//操作有效信号-握手
    output          o_operation_ready       ,//操作准备信号-准备

    input [15:0]    i_write_data            ,
    input           i_write_valid           ,
    output          o_write_ready           ,

    output [15:0]   o_read_data             ,
    output          o_read_valid            ,

    //对SDRAM   
    output          o_sdram_cs_n            ,//sdram的片选
    output          o_sdram_ras_n           ,//sdram的行有效
    output          o_sdram_cas_n           ,//sdram的列有效
    output          o_sdram_we_n            ,//sdram的写使能
    output          o_sdram_cke             ,//sdram的时钟有效
    output [12:0]   o_sdram_addr            ,//sdram的操作地址
    output [1:0]    o_sdram_ba              ,//sdram的Bank地址
    inout [15:0]    io_sdram_data            //sdram的读写数据
);

/***************function**************/

/***************parameter*************/
localparam  P_ST_INIT       = 0     ,//初始化
            P_ST_PRE        = 1     ,//预充电
            P_ST_AREFRESH   = 2     ,//自刷新
            P_ST_MRSET      = 3     ,//模式寄存器配置
            P_ST_IDLE       = 4     ,//空闲状态
            P_ST_ROW_ACT    = 5     ,//行激活
            P_ST_READ_CMD   = 6     ,//读指令
            P_ST_READ_DATA  = 7     ,//读数据
            P_ST_WRITE_CMD  = 8     ,//写指令
            P_ST_WRITE_DATA = 9     ,//写数据
            P_ST_PRE_WAIT   = 10    ;//等待预充电 等待结束进IDLE态

localparam  P_ARE_CNT       = (6400000/P_SDRAM_ROW_NUM) - 600;//15.6us - 6us = 13.6us

/***************port******************/             

/***************mechine***************/
reg [15:0]  r_st_current        ;
reg [15:0]  r_st_next           ;
reg [15:0]  r_st_cnt            ;
reg [15:0]  r_st_are_cnt        ;//在IDLE态进行自刷新需要的寄存器，极限为P_ARE_CNT
/***************reg*******************/
reg         ro_operation_ready  ;
reg         ro_write_ready      ; 
reg [15:0]  ro_read_data        ;           
reg         ro_read_valid       ;          
reg         ro_sdram_cs_n       ;           
reg         ro_sdram_ras_n      ;           
reg         ro_sdram_cas_n      ;           
reg         ro_sdram_we_n       ;           
reg         ro_sdram_cke        ;           
reg [12:0]  ro_sdram_addr       ;           
reg [1:0]   ro_sdram_ba         ; 

reg         ri_operation_type   ;       
reg [23:0]  ri_operation_addr   ;       
reg [9:0]   ri_operation_len    ;       
reg         ri_operation_valid  ;  
reg [15:0]  ri_write_data       ; 
reg         ri_write_valid      ;   

//三态门
reg [15:0]  rio_sdram_data      ;
reg         r_sdram_data_ctrl   ;
         
//读计数
reg [9:0]   r_read_cnt          ;
/***************wire******************/
wire        w_operation_active  ;
wire        w_write_active      ;

//三态门
wire        w_sdram_data        ;
/***************component*************/

/***************assign****************/
assign o_operation_ready    = ro_operation_ready                    ;
assign o_write_ready        = ro_write_ready                        ;
assign o_read_data          = ro_read_data                          ;           
assign o_read_valid         = ro_read_valid                         ;          
assign o_sdram_cs_n         = ro_sdram_cs_n                         ;           
assign o_sdram_ras_n        = ro_sdram_ras_n                        ;           
assign o_sdram_cas_n        = ro_sdram_cas_n                        ;           
assign o_sdram_we_n         = ro_sdram_we_n                         ;           
assign o_sdram_cke          = ro_sdram_cke                          ;           
assign o_sdram_addr         = ro_sdram_addr                         ;           
assign o_sdram_ba           = ro_sdram_ba                           ;

assign w_operation_active   = i_operation_valid & o_operation_ready ;
assign w_write_active       = i_write_valid & o_write_ready         ;

//三态门
assign io_sdram_data        = r_iic_sda_ctrl ? rio_sdram_data : {16{1'bz}};
assign w_sdram_data         = !r_iic_sda_ctrl ? io_sdram_data : 'd0;
/***************always****************/
//状态机
always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        r_st_current <= P_ST_INIT;
    end
    else begin
        r_st_current <= r_st_next;
    end
end

always @(*) begin
    case (r_st_current)
        P_ST_INIT       : r_st_next = r_st_cnt == P_TIME_INIT ? P_ST_PRE : P_ST_INIT;  
        P_ST_PRE        : r_st_next = r_st_cnt == P_TIME_TRP ? P_ST_AREFRESH : P_ST_PRE;
        P_ST_AREFRESH   : r_st_next = r_st_cnt == P_TIME_TRC ? P_ST_MRSET : P_ST_AREFRESH;
        P_ST_MRSET      : r_st_next = r_st_cnt == P_TIME_TRSC ? P_ST_IDLE : P_ST_MRSET; 
        P_ST_IDLE       : r_st_next = r_st_are_cnt == P_ARE_CNT ? P_ST_AREFRESH :
                                        w_operation_active ? P_ROW_ACT : P_ST_IDLE;
        P_ST_ROW_ACT    : r_st_next = r_st_cnt == P_TIME_TRCD ?
                                        ri_operation_type == 'd0 ? P_ST_READ_CMD : P_ST_WRITE_CMD
                                        : P_ST_ROW_ACT;
        P_ST_READ_CMD   : r_st_next = r_st_cnt == P_TIME_CL ? P_ST_READ_DATA : P_ST_READ_CMD; 
        P_ST_READ_DATA  : r_st_next = r_st_cnt == ri_operation_len - 1 ? P_ST_PRE_WAIT : P_ST_READ_DATA;
        P_ST_WRITE_CMD  : r_st_next = P_ST_WRITE_DATA; 
        P_ST_WRITE_DATA : r_st_next = r_st_cnt == ri_operation_len - 1 + P_TIME_TWR ? P_ST_PRE_WAIT : P_ST_WRITE_DATA;
        P_ST_PRE_WAIT   : r_st_next = r_st_cnt == P_TIME_TRP ? P_ST_IDLE : P_ST_PRE_WAIT;
        default         : r_st_next = P_ST_INIT;
    endcase
end

always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        r_st_cnt <= 'd0;
    end
    else if (r_st_current != r_st_next) begin
        r_st_cnt <= 'd0;
    end
    else begin
        r_st_cnt <= r_st_cnt + 1;
    end
end

always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        r_st_are_cnt <= 'd0;
    end
    else if (r_st_current == P_ST_AREFRESH) begin
        r_st_are_cnt <= 'd0;
    end
    else if (r_st_current > P_ST_MRSET && r_st_are_cnt < P_ARE_CNT) begin
        r_st_are_cnt <= r_st_are_cnt + 1;
    end
    else begin
        r_st_are_cnt <= r_st_are_cnt;
    end
end

//操作端口
always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        ro_operation_ready <= 'd1;
    end
    else if (w_operation_active) begin
        ro_operation_ready <= 'd0;
    end
    else if (r_st_are_cnt != P_ARE_CNT && r_st_current == P_ST_IDLE) begin
        ro_operation_ready <= 'd1;
    end
    else begin
        ro_operation_ready <= ro_operation_ready;
    end
end

always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        ro_write_ready <= 'd1;
    end
    else if (w_write_active) begin
        ro_write_ready <= 'd0;
    end
    else if (r_st_current == P_ST_WRITE_CMD || r_st_current == P_ST_WRITE_DATA) begin
        ro_write_ready <= 'd1;
    end

    else begin
        ro_write_ready <= ro_write_ready;
    end
end

always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        ri_operation_type   <= 'd0;
        ri_operation_addr   <= 'd0;
        ri_operation_len    <= 'd0;
        ri_operation_valid  <= 'd0;
    end
    else if (w_operation_active) begin
        ri_operation_type   <= i_operation_type     ;
        ri_operation_addr   <= i_operation_addr     ;
        ri_operation_len    <= i_operation_len      ;
        ri_operation_valid  <= i_operation_valid    ;
    end
    else begin
        ri_operation_type   <= ri_operation_type    ;
        ri_operation_addr   <= ri_operation_addr    ;
        ri_operation_len    <= ri_operation_len     ;
        ri_operation_valid  <= ri_operation_valid   ;
    end
end

always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        ri_write_data   <= 'd0;
        ri_write_valid  <= 'd0;
    end
    else if (w_write_active) begin
        ri_write_data   <= i_write_data     ;
        ri_write_valid  <= i_write_valid    ;
    end
    else begin
        ri_write_data   <= ri_write_data    ;
        ri_write_valid  <= ri_write_valid   ;
    end
end

always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        ro_read_data <= 'd0;
    end
    else 
        ro_read_data <= w_sdram_data;
end

always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        ro_read_valid <='d0;
    end
    else if (r_read_cnt == ri_operation_len - 1) begin
        ro_read_valid <= 'd0;
    end
    else if (r_st_current == P_ST_READ_DATA && r_st_cnt == 0) begin
        ro_read_valid <= 'd1;
    end
    else begin
        ro_read_valid <= ro_read_valid;
    end
end

always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        r_read_cnt <= 'd0;
    end
    else if (r_read_cnt == ri_operation_len - 1) begin
        r_read_cnt <= 'd0;
    end
    else if (r_st_current == P_READ_DATA) begin
        r_read_cnt <= r_read_cnt + 1;
    end
    else begin
        r_read_cnt <= r_read_cnt;
    end
end

//对SDRAM 
always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        ro_sdram_cs_n   <= 'd0;          
        ro_sdram_ras_n  <= 'd0;          
        ro_sdram_cas_n  <= 'd0;          
        ro_sdram_we_n   <= 'd0;          
        ro_sdram_cke    <= 'd0;          
    end
    else if (r_st_current == P_ST_INIT) begin
        ro_sdram_cs_n   <= 'd0;          
        ro_sdram_ras_n  <= 'd0;          
        ro_sdram_cas_n  <= 'd0;          
        ro_sdram_we_n   <= 'd0;          
        ro_sdram_cke    <= 'd0;             
    end
    else if (r_st_current == P_ST_PRE) begin
        ro_sdram_cs_n   <= 'd0;          
        ro_sdram_ras_n  <= 'd0;          
        ro_sdram_cas_n  <= 'd1;          
        ro_sdram_we_n   <= 'd0;          
        ro_sdram_cke    <= 'd1;          
    end
    else if (r_st_current == P_ST_AREFRESH) begin
        ro_sdram_cs_n   <= 'd0;          
        ro_sdram_ras_n  <= 'd0;          
        ro_sdram_cas_n  <= 'd0;          
        ro_sdram_we_n   <= 'd1;          
        ro_sdram_cke    <= 'd1;          
    end
    else if (r_st_current == P_ST_MRSET) begin
        ro_sdram_cs_n   <= 'd0;          
        ro_sdram_ras_n  <= 'd0;          
        ro_sdram_cas_n  <= 'd0;          
        ro_sdram_we_n   <= 'd0;          
        ro_sdram_cke    <= 'd1;          
    end
    else if (r_st_current == P_ST_IDLE) begin
        ro_sdram_cs_n   <= 'd1;          
        ro_sdram_ras_n  <= 'd1;          
        ro_sdram_cas_n  <= 'd1;          
        ro_sdram_we_n   <= 'd1;          
        ro_sdram_cke    <= 'd0;          
    end    
    else if (r_st_current == P_ST_ROW_ACT) begin
        ro_sdram_cs_n   <= 'd0;          
        ro_sdram_ras_n  <= 'd0;          
        ro_sdram_cas_n  <= 'd1;          
        ro_sdram_we_n   <= 'd1;          
        ro_sdram_cke    <= 'd1;          
    end
    else if (r_st_current == P_ST_READ_CMD) begin
        ro_sdram_cs_n   <= 'd0;          
        ro_sdram_ras_n  <= 'd1;          
        ro_sdram_cas_n  <= 'd0;          
        ro_sdram_we_n   <= 'd1;          
        ro_sdram_cke    <= 'd1;          
    end    
    else if (r_st_current == P_ST_READ_DATA) begin
        ro_sdram_cs_n   <= 'd0;          
        ro_sdram_ras_n  <= 'd1;          
        ro_sdram_cas_n  <= 'd0;          
        ro_sdram_we_n   <= 'd1;          
        ro_sdram_cke    <= 'd1;           
    end
    else if (r_st_current == P_ST_WRITE_CMD) begin
        ro_sdram_cs_n   <= 'd0;          
        ro_sdram_ras_n  <= 'd1;          
        ro_sdram_cas_n  <= 'd0;          
        ro_sdram_we_n   <= 'd0;          
        ro_sdram_cke    <= 'd1;          
    end
    else if (r_st_current == P_ST_WRITE_DATA) begin
        ro_sdram_cs_n   <= 'd0;          
        ro_sdram_ras_n  <= 'd1;          
        ro_sdram_cas_n  <= 'd0;          
        ro_sdram_we_n   <= 'd0;          
        ro_sdram_cke    <= 'd1;          
    end
    else if (r_st_current == P_ST_PRE_WAIT) begin
        ro_sdram_cs_n   <= 'd0;          
        ro_sdram_ras_n  <= 'd1;          
        ro_sdram_cas_n  <= 'd1;          
        ro_sdram_we_n   <= 'd0;          
        ro_sdram_cke    <= 'd1;          
    end
    else begin
        ro_sdram_cs_n   <= ro_sdram_cs_n    ;          
        ro_sdram_ras_n  <= ro_sdram_ras_n   ;           
        ro_sdram_cas_n  <= ro_sdram_cas_n   ;          
        ro_sdram_we_n   <= ro_sdram_we_n    ;          
        ro_sdram_cke    <= ro_sdram_cke     ;
    end  
end

always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        ro_sdram_addr   <= 'd0;
        ro_sdram_ba     <= 'd0;
    end
    else if (r_st_current == P_ST_PRE && r_st_cnt == 0) begin
        ro_sdram_addr   <= 'b0000100000000;
        ro_sdram_ba     <= 'd0;
    end
    else if (r_st_current == P_ST_MRSET && r_st_cnt == 0 ) begin
        ro_sdram_addr   <= 'b0000000001001;
        ro_sdram_ba     <= 'b11;  
    end
    else if (r_st_current == P_ST_ROW_ACT && r_st_cnt == 0 ) begin
        ro_sdram_addr   <= ri_operation_addr[21:9];
        ro_sdram_ba     <= ri_operation_addr[23:21];  
    end
    else if ((r_st_current == P_ST_READ_CMD || r_st_current == P_ST_WRITE_CMD) && r_st_cnt == 0) begin
        ro_sdram_addr   <= {4'b0010,ri_operation_addr[8:0]};
        ro_sdram_ba     <= ri_operation_addr[23:22]; 
    end
    else begin
        ro_sdram_addr   <= 'b1111111111111;
        ro_sdram_ba     <= 'b11;
    end
end

always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        rio_sdram_data <= 'd0;
    end
    else begin
        rio_sdram_data <= io_sdram_data;
    end
end 

always @(posedge i_clk,posedge i_rst) begin
    if (i_rst) begin
        r_sdram_data_ctrl <= 'd0;
    end
    else if (r_st_current == P_ST_WRITE_DATA && r_st_cnt == ri_operation_len - 1) begin
        r_sdram_data_ctrl <= 'd0;
    end
    else if (r_st_current == P_ST_WRITE_CMD) begin
        r_sdram_data_ctrl <= 'd1;
    end
    else begin
        r_sdram_data_ctrl <= r_sdram_data_ctrl;
    end
end

endmodule

