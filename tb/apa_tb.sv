`include "apa_interface.sv"
`include "apa_packet.sv"


module apa_tb;

    // Parameters
    localparam int unsigned DATA_WIDTH = 64;
    localparam int unsigned ID_WIDTH = 1;
    localparam int unsigned DEST_WIDTH = 1;
    localparam int unsigned USER_WIDTH = 1;
    localparam int unsigned AMOUNT_BLOCKS = 4;

    int unsigned min_size_pkt = 100;
    int unsigned max_size_pkt = 200;

    //Ports
    reg axis_aclk;
    reg axis_aresetn;


    axis_if #(
        .DATA_WIDTH (DATA_WIDTH),
        .ID_WIDTH   (ID_WIDTH),
        .DEST_WIDTH (DEST_WIDTH),
        .USER_WIDTH (USER_WIDTH)
    ) s_axis_if (axis_aclk, axis_aresetn);

    axis_if #(
        .DATA_WIDTH (DATA_WIDTH),
        .ID_WIDTH   (ID_WIDTH),
        .DEST_WIDTH (DEST_WIDTH),
        .USER_WIDTH (USER_WIDTH)
    ) m_axis_if (axis_aclk, axis_aresetn);

    mailbox #(
        packet_axis #(
            .DATA_WIDTH (DATA_WIDTH),
            .ID_WIDTH   (ID_WIDTH),
            .DEST_WIDTH (DEST_WIDTH),
            .USER_WIDTH (USER_WIDTH)
        )
    ) mbx_gen2scb, mbx_mon2scb;

    mailbox #(
        packet_axis #(
            .DATA_WIDTH (DATA_WIDTH),
            .ID_WIDTH   (ID_WIDTH),
            .DEST_WIDTH (DEST_WIDTH),
            .USER_WIDTH (USER_WIDTH)
        )
    ) word_collection;//для коллекционирования отдельных слов, которые регистрируем от интерфейса m_axis


    packet_axis #(
        .DATA_WIDTH (DATA_WIDTH),
        .ID_WIDTH   (ID_WIDTH),
        .DEST_WIDTH (DEST_WIDTH),
        .USER_WIDTH (USER_WIDTH)
    ) s_axis_pkt, m_axis_pkt, p;

    axis_packet_aligned_top # (
        .DATA_WIDTH     (DATA_WIDTH),
        .ID_WIDTH       (ID_WIDTH),
        .DEST_WIDTH     (DEST_WIDTH),
        .USER_WIDTH     (USER_WIDTH),
        .AMOUNT_BLOCKS  (AMOUNT_BLOCKS)
    ) DUT (
        .axis_aclk_i    (axis_aclk          ),
        .axis_aresetn_i (axis_aresetn       ),

        .s_axis_tvalid_i(s_axis_if.tvalid   ),
        .s_axis_tdata_i (s_axis_if.tdata    ),
        .s_axis_tstrb_i (s_axis_if.tstrb    ),
        .s_axis_tkeep_i (s_axis_if.tkeep    ),
        .s_axis_tid_i   (s_axis_if.tid      ),
        .s_axis_tdest_i (s_axis_if.tdest    ),
        .s_axis_tuser_i (s_axis_if.tuser    ),
        .s_axis_tlast_i (s_axis_if.tlast    ),

        .m_axis_tvalid_o(m_axis_if.tvalid   ),
        .m_axis_tdata_o (m_axis_if.tdata    ),
        .m_axis_tstrb_o (m_axis_if.tstrb    ),
        .m_axis_tkeep_o (m_axis_if.tkeep    ),
        .m_axis_tid_o   (m_axis_if.tid      ),
        .m_axis_tdest_o (m_axis_if.tdest    ),
        .m_axis_tuser_o (m_axis_if.tuser    ),
        .m_axis_tlast_o (m_axis_if.tlast    )
    );

    assign m_axis_if.tready = 1'b1;
    assign s_axis_if.tready = 1'b1;

    task gen_reset();
        axis_aresetn <= 1'b0;
        repeat(10) @(posedge axis_aclk);
        axis_aresetn <= 1'b1;
    endtask

    task s_axis_reset_port();
        s_axis_if.tdata   <= '0;
        s_axis_if.tid     <= '0;
        s_axis_if.tdest   <= '0;
        s_axis_if.tuser   <= '0;
        s_axis_if.tkeep   <= '0;
        s_axis_if.tstrb   <= '0;
        s_axis_if.tlast   <= '0;
        s_axis_if.tvalid  <= '0;
    endtask


    task gen_and_drv();
        s_axis_pkt = new();

        if(!s_axis_pkt.randomize with {
            len inside {[min_size_pkt:max_size_pkt]};
        }) begin
            $display("Error randomization packet for axi stream sink...");
            $fatal();
        end

        mbx_gen2scb.put(s_axis_pkt);

        s_axis_if.tid     <= s_axis_pkt.id;
        s_axis_if.tdest   <= s_axis_pkt.dest;
        s_axis_if.tuser   <= s_axis_pkt.user;

        for(int i = 0; i < s_axis_pkt.data.size(); i++) begin
            s_axis_if.tdata   <= s_axis_pkt.data[i];
            s_axis_if.tkeep   <= s_axis_pkt.keep[i];
            s_axis_if.tstrb   <= s_axis_pkt.keep[i];
            s_axis_if.tlast   <= i == (s_axis_pkt.data.size()-1);
            s_axis_if.tvalid  <= 1'b1;
            @(posedge axis_aclk);
        end
        s_axis_reset_port();
    endtask


    task monitor();
        @(posedge axis_aclk);
        if(m_axis_if.tready && m_axis_if.tvalid) begin
            p = new();
            if(!p.randomize() with {
                len == 1;
            }) begin //нужно создать однословный пакет для буферизации
                $display("Error randomization in monitor...");
                $fatal();
            end

            p.data[0]   = m_axis_if.tdata;
            p.id        = m_axis_if.tid;
            p.dest      = m_axis_if.tdest;
            p.user      = m_axis_if.tuser;
            p.keep[0]   = m_axis_if.tkeep;
            p.last      = m_axis_if.tlast;
            word_collection.put(p);

            if(m_axis_if.tlast) begin//детектировано последнее слово в пакете, можно начать сборку пакета в один класс
                int size_pkt;

                size_pkt = word_collection.num();

                //создаем класс пакета
                p = new();
                if(!p.randomize() with {
                    len == size_pkt;
                }) begin
                    $display("Error randomization in monitor, last packet...");
                    $fatal();
                end
                /*
                    теперь извлекаем последовательно содержимое очереди 
                    с коллекцией отдельных слов word_collection
                    и собираем класс полного пакета p;
                    Другие поля (dest, id, last) одинаковы на протяжении всего пакета,
                    поэтому они не индексируются, а назначаются один раз для всего пакета
                */
                for(int i = 0; i < size_pkt; i++) begin
                    packet_axis #(
                        .DATA_WIDTH (DATA_WIDTH),
                        .ID_WIDTH   (ID_WIDTH),
                        .DEST_WIDTH (DEST_WIDTH),
                        .USER_WIDTH (USER_WIDTH)
                    ) pkt;
                    
                    word_collection.get(pkt);
                    
                    p.data[i]   = pkt.data[0];
                    p.keep[i]   = pkt.keep[0];

                    if(i == size_pkt-1) begin
                        p.last  = pkt.last;
                        p.id    = pkt.id;
                        p.dest  = pkt.dest;
                        p.user  = pkt.user;
                    end
                end

                word_collection = new(); // уничтожаем старый объект и создаем новый
                mbx_mon2scb.put(p); // сохраняем пакет целиком
            end
        end
    endtask

    task scoreboard();
        packet_axis #(
            .DATA_WIDTH (DATA_WIDTH),
            .ID_WIDTH   (ID_WIDTH),
            .DEST_WIDTH (DEST_WIDTH),
            .USER_WIDTH (USER_WIDTH)
        ) s_pkt, m_pkt;        

        mbx_gen2scb.get(m_pkt);
        mbx_mon2scb.get(s_pkt);

        // TO DO
        // проверка будет написана позднее

    endtask


    always begin
        axis_aclk = 1'b0;
        #10;
        axis_aclk = 1'b1;
        #10;
    end


    initial begin
        mbx_gen2scb = new();
        mbx_mon2scb = new();
        s_axis_reset_port();
        gen_reset();

        fork
            for(int i = 0; i < 100; i++) begin
                gen_and_drv();
            end
            forever begin
                monitor();

            end
        join_none

    end

endmodule