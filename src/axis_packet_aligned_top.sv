module axis_packet_aligned_top #(
    parameter int unsigned DATA_WIDTH = 32,
    parameter int unsigned ID_WIDTH   = 1,
    parameter int unsigned DEST_WIDTH = 1/*,
    parameter int unsigned USER_WIDTH = 1*/
) (
    // common
    input   logic                       axis_aclk_i,
    input   logic                       axis_aresetn_i,

    // s_axis
    input   logic   [DATA_WIDTH-1:0]    s_axis_tdata_i,
    input   logic   [DATA_WIDTH/8-1:0]  s_axis_tstrb_i,
    input   logic   [DATA_WIDTH/8-1:0]  s_axis_tkeep_i,
    input   logic   [ID_WIDTH-1:0]      s_axis_tid_i,
    input   logic   [DEST_WIDTH-1:0]    s_axis_tdest_i,
    // input   logic   [USER_WIDTH-1:0]    s_axis_tuser_i,
    output  logic                       s_axis_tready_o,
    input   logic                       s_axis_tlast_i,

    // m_axis
    output  logic   [DATA_WIDTH-1:0]    m_axis_tdata_o,
    output  logic   [DATA_WIDTH/8-1:0]  m_axis_tstrb_o,
    output  logic   [DATA_WIDTH/8-1:0]  m_axis_tkeep_o,
    output  logic   [ID_WIDTH-1:0]      m_axis_tid_o,
    output  logic   [DEST_WIDTH-1:0]    m_axis_tdest_o,
    // output  logic   [USER_WIDTH-1:0]    m_axis_tuser_o,
    input   logic                       m_axis_tready_i,
    output  logic                       m_axis_tlast_o

);

/***********************************************************************************************************************/
/*******************************************            Parameters       ***********************************************/
/***********************************************************************************************************************/
    localparam int unsigned STRB_WIDTH = DATA_WIDTH/8;
    localparam int unsigned KEEP_WIDTH = DATA_WIDTH/8;





/***********************************************************************************************************************/
/*******************************************            Declaration      ***********************************************/
/***********************************************************************************************************************/

/***********************************************************************************************************************/
/*******************************************            Behavior         ***********************************************/
/***********************************************************************************************************************/

endmodule