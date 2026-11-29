`timescale 1ns/1ps
/*
    Input beats (with gaps in valid bytes)
         ┌────────────┐
    Beat0│B0 B1 .  .  │ 2 bytes
         ├────────────┤
    Beat1│B2 B3 B4 B5 │ 4 bytes
         ├────────────┤
    Beat2│B6 .  .  .  │ 1 byte (tlast)
         └────────────┘
               │
               │
               ▼
        Output words (packed)
         ┌────────────┐
    Word0│B0 B1 B2 B3 │ tkeep=1111  tlast=0
         ├────────────┤
    Word1│B4 B5 B6 .  │ tkeep=0111  tlast=1
         └────────────┘
*/
module axis_tkeep_compact #(
    parameter int DATA_WIDTH = 32
) (
    input  logic                    aclk,
    input  logic                    aresetn,

    input  logic [DATA_WIDTH-1:0]   s_tdata,
    input  logic [DATA_WIDTH/8-1:0] s_tkeep,
    input  logic                    s_tvalid,
    input  logic                    s_tlast,
    output logic                    s_tready,

    output logic [DATA_WIDTH-1:0]   m_tdata,
    output logic [DATA_WIDTH/8-1:0] m_tkeep,
    output logic                    m_tvalid,
    output logic                    m_tlast,
    input  logic                    m_tready
);

    localparam int BYTES = DATA_WIDTH / 8;
    localparam int ACC_W = (BYTES > 1) ? $clog2(BYTES + 1) : 1;
    localparam int WIDE  = 2 * DATA_WIDTH;

    typedef enum logic {S_ACC, S_FLUSH} state_t;
    state_t state;

    // Аккумулятор (это и есть "побайтовый write pointer")
    logic [DATA_WIDTH-1:0] acc_data;
    logic [ACC_W-1:0]      acc_bytes;

    // Выходной skid-регистр
    logic                  out_valid;
    logic [DATA_WIDTH-1:0] out_data;
    logic [BYTES-1:0]      out_keep;
    logic                  out_last;

    // ---- комбинационное ----
    logic [DATA_WIDTH-1:0] keep_mask;
    logic [DATA_WIDTH-1:0] masked_tdata;
    logic [ACC_W-1:0]      beat_n;
    logic [WIDE-1:0]       combined;
    logic [ACC_W:0]        combined_bytes;
    logic                  emit_full;
    logic                  emit_partial;
    logic                  accept;

    always_comb begin
        keep_mask = '0;
        for (int i = 0; i < BYTES; i++)
            keep_mask[i*8 +: 8] = {8{s_tkeep[i]}};
    end

    assign masked_tdata = keep_mask & s_tdata;
    assign beat_n       = ACC_W'($countones(s_tkeep));

    assign combined = {{DATA_WIDTH{1'b0}}, acc_data}
                    | ({{DATA_WIDTH{1'b0}}, masked_tdata} << (acc_bytes * 8));

    assign combined_bytes = {1'b0, acc_bytes} + {1'b0, beat_n};

    // Решение "что делать с beat'ом" — уже ПОСЛЕ его приёма,
    // поэтому спокойно зависит от tkeep/tlast: tready от них не зависит.
    assign emit_full    = (combined_bytes >= ACC_W'(BYTES));
    assign emit_partial = !emit_full & s_tlast;

    // ---- AXI-корректный tready: только состояние и downstream ----
    assign s_tready = (state == S_ACC) & (!out_valid | m_tready);
    assign accept = (state == S_ACC) & s_tvalid & s_tready;


    // ---- последовательностное ----
    always_ff @(posedge aclk) begin
        if (!aresetn) begin
            state     <= S_ACC;
            acc_data  <= '0;
            acc_bytes <= '0;
            out_valid <= 1'b0;
            out_data  <= '0;
            out_keep  <= '0;
            out_last  <= 1'b0;
        end else begin
            if (out_valid && m_tready) begin
                out_valid <= 1'b0;
            end

            case (state)
                S_ACC: if (accept) begin
                    if (emit_full) begin
                        out_valid <= 1'b1;
                        out_data  <= combined[DATA_WIDTH-1:0];
                        out_keep  <= {BYTES{1'b1}};
                        // tlast на полном слове — только если ровно в границу
                        out_last  <= s_tlast & (combined_bytes == ACC_W'(BYTES));

                        acc_data  <= combined[WIDE-1:DATA_WIDTH];
                        acc_bytes <= combined_bytes[ACC_W-1:0] - ACC_W'(BYTES);

                        // на tlast'е остался хвост -> 2-й выход через S_FLUSH
                        if (s_tlast && (combined_bytes > ACC_W'(BYTES))) begin
                            state <= S_FLUSH;
                        end
                    end else if (emit_partial) begin
                        out_valid <= 1'b1;
                        out_data  <= combined[DATA_WIDTH-1:0];
                        out_keep  <= (BYTES'('d1) << combined_bytes[ACC_W-1:0]) - 1'b1;
                        out_last  <= 1'b1;
                        acc_data  <= '0;
                        acc_bytes <= '0;
                    end else begin
                        acc_data  <= combined[DATA_WIDTH-1:0];
                        acc_bytes <= combined_bytes[ACC_W-1:0];
                    end
                end

                S_FLUSH: if (!out_valid || m_tready) begin
                    out_valid <= 1'b1;
                    out_data  <= acc_data;
                    out_keep  <= (BYTES'('d1) << acc_bytes) - 1'b1;
                    out_last  <= 1'b1;
                    acc_data  <= '0;
                    acc_bytes <= '0;
                    state     <= S_ACC;
                end
            endcase
        end
    end

    assign m_tvalid = out_valid;
    assign m_tdata  = out_data;
    assign m_tkeep  = out_keep;
    assign m_tlast  = out_last;


    // assertion
    // Вспомогательная функция: проверка, что tkeep — это непрерывная последовательность единиц с младших битов
    function automatic bit is_contiguous_low(logic [BYTES-1:0] k);
        // k является непрерывной последовательностью единиц с бита 0, это значит что (k+1) — степень двойки.
        // Например: 0011 (3), 3+1=4 (100) — да; 0110 (6), 6+1=7 (111) — нет.
        return ((k + 1) & k) == 0;
    endfunction

    // "Забор" запрещён: tkeep всегда должен быть непрерывным с младших битов
    // (проверяется на каждом принятом beat'е, независимо от tlast)
    a_tkeep_contiguous_always: assert property (
        @(posedge aclk) disable iff (!aresetn)
        (s_tvalid & s_tready) |-> is_contiguous_low(s_tkeep)
    ) else $error("TKEEP %b is not contiguous from bit 0", s_tkeep);

    // Не-последний beat: tkeep обязан быть полным (все единицы)
    a_tkeep_full_on_non_last: assert property (
        @(posedge aclk) disable iff (!aresetn)
        (m_tvalid & m_tready & !m_tlast) |-> (m_tkeep == {BYTES{1'b1}})
    ) else $error("TKEEP must be all 1s on non-last beat, got %b", s_tkeep);

    // Последний beat: tkeep может быть частичным, но не может быть нулевым (пустой пакет)
    a_tkeep_not_zero_on_slast: assert property (
        @(posedge aclk) disable iff (!aresetn)
        (s_tvalid & s_tready & s_tlast) |-> (s_tkeep != '0)
    ) else $error("STKEEP is zero on last beat (empty packet is illegal)");

        a_tkeep_not_zero_on_mlast: assert property (
        @(posedge aclk) disable iff (!aresetn)
        (m_tvalid & m_tready & m_tlast) |-> (m_tkeep != '0)
    ) else $error("MTKEEP is zero on last beat (empty packet is illegal)");

endmodule