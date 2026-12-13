`timescale 1ns/1ps
`include "atc_packet.sv"

module axis_tkeep_compact_tb();

    localparam int unsigned NUM_TESTS = 100_000;
    localparam int unsigned MAX_PACKET_LEN = 1000; // symbols
    localparam int unsigned MIN_PACKET_LEN = 1; // symbols

    localparam int unsigned MIN_VLD_PAUSE = 0;
    localparam int unsigned MAX_VLD_PAUSE = 2;

    localparam int unsigned TIMEOUT = 100_000_000; // ticks

    localparam int unsigned SYMBOL_WIDTH = 8;
    localparam int unsigned KEEP_WIDTH = 4; // 2, 4, 8, 16, 32, 64, ...
    localparam int unsigned DATA_WIDTH = KEEP_WIDTH*SYMBOL_WIDTH;


    logic                   aclk;
    logic                   aresetn;

    logic [DATA_WIDTH-1:0]  s_tdata;
    logic [KEEP_WIDTH-1:0]  s_tkeep;
    logic                   s_tvalid;
    logic                   s_tlast;
    logic                   s_tready;

    logic [DATA_WIDTH-1:0]  m_tdata;
    logic [KEEP_WIDTH-1:0]  m_tkeep;
    logic                   m_tvalid;
    logic                   m_tlast;
    logic                   m_tready;

    mailbox #(atc_packet #(SYMBOL_WIDTH)) gen2drv = new();
    mailbox #(atc_packet #(SYMBOL_WIDTH)) smon2scb = new();
    mailbox #(atc_packet #(SYMBOL_WIDTH)) mmon2scb = new();

    always begin
        aclk = 1'b0;
        #10;
        aclk = 1'b1;
        #10;
    end


    task gen_reset();
        aresetn <= 1'b0;
        repeat(10) @(posedge aclk);
        aresetn <= 1'b1;
        repeat(10) @(posedge aclk);
    endtask


    task generator();
        atc_packet#(SYMBOL_WIDTH) pkt;
        for (int i = 0; i < NUM_TESTS; i++) begin
            pkt = new();
            if (!pkt.randomize() with {
                size >= MIN_PACKET_LEN;
                size <= MAX_PACKET_LEN;
            }) begin
                $error("Failed randomization packet!");
            end
            gen2drv.put(pkt);
        end
        $display("Generation test sequence is successfull!");
    endtask

    task saxi_driver();
        atc_packet#(SYMBOL_WIDTH) pkt;
        int unsigned cnt_symb, rand_tkeep_symbols, idx_symb;
        logic [DATA_WIDTH-1:0] tdata_next;
        logic [KEEP_WIDTH-1:0] tkeep_next;

        s_tdata <= '0;
        s_tkeep <= '0;
        s_tvalid <= '0;
        s_tlast <= '0;

        wait(aresetn);
        repeat(10) @(posedge aclk);

        forever begin
            gen2drv.get(pkt);
            smon2scb.put(pkt); // копируем пакет для проверки в scoreboard
            cnt_symb = pkt.size;

            idx_symb = 0;
            while(cnt_symb > 0) begin
                rand_tkeep_symbols = $urandom_range(KEEP_WIDTH, 1);
                if(rand_tkeep_symbols >= cnt_symb) begin
                    rand_tkeep_symbols = cnt_symb;
                end
                cnt_symb = cnt_symb - rand_tkeep_symbols;

                tdata_next = '0;
                tkeep_next = '0;
                for (int unsigned i = 0; i < rand_tkeep_symbols; i++) begin
                    tdata_next[i*SYMBOL_WIDTH+:SYMBOL_WIDTH] = pkt.data[idx_symb];
                    tkeep_next[i] = 1;
                    idx_symb++;
                end

                s_tdata <= tdata_next;
                s_tkeep <= tkeep_next;
                s_tvalid <= 1'b1;
                s_tlast <= cnt_symb == '0;

                do begin
                    @(posedge aclk);
                end
                while(~s_tready);

                s_tdata <= '0;
                s_tkeep <= '0;
                s_tvalid <= '0;
                s_tlast <= '0;

                repeat($urandom_range(MAX_VLD_PAUSE, MIN_VLD_PAUSE)) @(posedge aclk);
            end
        end
    endtask

    task saxi_monitor();
        /*смысла в мониторе особого нет, можно сразу положить транзакции из драйвера*/
    endtask

    task maxi_driver();
        m_tready <= 1'b0;
        wait(aresetn);

        forever begin
            m_tready <= $urandom_range(1,0);
            @(posedge aclk);
        end
    endtask

    task maxi_monitor();
        atc_packet #(SYMBOL_WIDTH) pkt;
        automatic mailbox mbx_symb = new();
        int unsigned mbx_symb_size;

        wait(aresetn);

        forever begin
            @(posedge aclk);
            if(m_tready && m_tvalid) begin
                for(int unsigned i = 0; i < KEEP_WIDTH; i++) begin
                    if(m_tkeep[i]) begin
                        mbx_symb.put(m_tdata[i*SYMBOL_WIDTH+:SYMBOL_WIDTH]);
                    end
                end
                if(m_tlast) begin
                    pkt = new();
                    if(!pkt.randomize() with{
                        size == mbx_symb.num();
                    }) begin
                        $fatal("Error randomization packet in m axi monitor!");
                    end
                    mbx_symb_size = mbx_symb.num();
                    for(int unsigned i = 0; i < mbx_symb_size; i++) begin
                        logic [SYMBOL_WIDTH-1:0] symb;
                        mbx_symb.get(symb);
                        pkt.data[i] = symb;
                    end
                    mmon2scb.put(pkt);
                end
            end
        end
    endtask


    task scoreboard();
        automatic bit status_flag = 1;
        atc_packet #(SYMBOL_WIDTH) s_pkt, m_pkt;
        int unsigned s_pkt_len, m_pkt_len;

        for(int unsigned i = 0; i < NUM_TESTS; i++) begin
            smon2scb.get(s_pkt);
            mmon2scb.get(m_pkt);

            // -------------- check size --------------
            s_pkt_len = s_pkt.size;
            m_pkt_len = m_pkt.size;

            if(s_pkt_len != m_pkt_len) begin
                status_flag = 0;
                $error("The packet lengths do not match! Received: %0d, expected: %0d", m_pkt_len, s_pkt_len);
                continue; // в таком случае payload не проверяется
            end

            // -------------- check payload --------------
            for(int unsigned j = 0; j < s_pkt_len; j++) begin
                if(s_pkt.data[j] != m_pkt.data[j]) begin
                    status_flag = 0;
                    $error("The symbols in the packages do not match! Idx: %0d, received: %0x, expected: %0x", j, m_pkt.data[j], s_pkt.data[j]);
                    break; // нет смысла дальше плодить ошибки - останавливаем проверку этого пакета
                end
            end
        end

        if(gen2drv.num() > 0) begin
            status_flag = 0;
            $error("The gen2drv queue is not empty!");
        end
        if(smon2scb.num() > 0) begin
            status_flag = 0;
            $error("The smon2scb queue is not empty!");
        end
        if(mmon2scb.num() > 0) begin
            status_flag = 0;
            $error("The mmon2scb queue is not empty!");
        end

        if(status_flag) begin
            $display("************** TEST PASSED **************");
        end else begin
            $display("***********!!! TEST FAILED !!!***********");
        end
        $stop();
    endtask

    task timeout();
        repeat(TIMEOUT) @(posedge aclk);
        $display("***********!!! TIMEOUT !!!***********");
        $display("***********!!! TEST FAILED !!!***********");
        $fatal();
    endtask


    initial begin
        fork
            gen_reset();
            generator();
            saxi_driver();
            saxi_monitor();
            maxi_driver();
            maxi_monitor();
            timeout();
        join_none

        fork
            scoreboard();
        join
    end

    axis_tkeep_compact # (
        .SYMBOL_WIDTH(SYMBOL_WIDTH),
        .KEEP_WIDTH(KEEP_WIDTH)
    ) DUT (
        .aclk   (aclk),
        .aresetn(aresetn),

        .s_tdata (s_tdata),
        .s_tkeep (s_tkeep),
        .s_tvalid(s_tvalid),
        .s_tlast (s_tlast),
        .s_tready(s_tready),

        .m_tdata (m_tdata),
        .m_tkeep (m_tkeep),
        .m_tvalid(m_tvalid),
        .m_tlast (m_tlast),
        .m_tready(m_tready)
    );

endmodule