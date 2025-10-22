interface axis_if #(
    parameter int unsigned DATA_WIDTH = 32,
    parameter int unsigned ID_WIDTH   = 1,
    parameter int unsigned DEST_WIDTH = 1,
    parameter int unsigned USER_WIDTH = 1
)(
    input   logic   axis_aclk_i,
    input   logic   axis_aresetn_i
);
    // local parameters
    localparam int unsigned STRB_WIDTH = DATA_WIDTH/8;
    localparam int unsigned KEEP_WIDTH = DATA_WIDTH/8;

    // Signals
    typedef   logic   [DATA_WIDTH-1:0]    tdata_t;
    typedef   logic   [STRB_WIDTH-1:0]    tstrb_t;
    typedef   logic   [KEEP_WIDTH-1:0]    tkeep_t;
    typedef   logic   [ID_WIDTH-1:0]      tid_t;
    typedef   logic   [DEST_WIDTH-1:0]    tdest_t;
    typedef   logic   [USER_WIDTH-1:0]    tuser_t;
    typedef   logic                       tready_t;
    typedef   logic                       tlast_t;

    logic     tvalid;
    tready_t  tready;
    tdata_t   tdata;
    tstrb_t   tstrb;
    tkeep_t   tkeep;
    tlast_t   tlast;
    tid_t     tid;
    tdest_t   tdest;
    tuser_t   tuser;

    // Modports
    modport TX(output tvalid, tdata, tstrb, tkeep, tlast, tid, tdest, tuser, input  tready);
    modport RX(input  tvalid, tdata, tstrb, tkeep, tlast, tid, tdest, tuser, output tready);
    modport Monitor(input  tvalid, tdata, tstrb, tkeep, tlast, tid, tdest, tuser, tready);


    // Assertion
    assert property (
        @(posedge axis_aclk_i) disable iff(!axis_aresetn_i)
        tvalid && !tready |=> $stable(tdata)
    );
    assert property (
        @(posedge axis_aclk_i) disable iff(!axis_aresetn_i)
        tvalid && !tready |=> $stable(tstrb)
    );
    assert property (
        @(posedge axis_aclk_i) disable iff(!axis_aresetn_i)
        tvalid && !tready |=> $stable(tkeep)
    );
    assert property (
        @(posedge axis_aclk_i) disable iff(!axis_aresetn_i)
        tvalid && !tready |=> $stable(tlast)
    );
    assert property (
        @(posedge axis_aclk_i) disable iff(!axis_aresetn_i)
        tvalid && !tready |=> $stable(tid)
    );
    assert property (
        @(posedge axis_aclk_i) disable iff(!axis_aresetn_i)
        tvalid && !tready |=> $stable(tdest)
    );
    assert property (
        @(posedge axis_aclk_i) disable iff(!axis_aresetn_i)
        tvalid && !tready |=> $stable(tuser)
    );
    assert property (
        @(posedge axis_aclk_i) disable iff(!axis_aresetn_i)
        tvalid && !tready |=> tvalid
    );
endinterface