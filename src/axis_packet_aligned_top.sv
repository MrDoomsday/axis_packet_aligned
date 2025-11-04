module axis_packet_aligned_top #(
    parameter int unsigned DATA_WIDTH = 64,
    parameter int unsigned ID_WIDTH   = 1,
    parameter int unsigned DEST_WIDTH = 1,
    parameter int unsigned USER_WIDTH = 1,

    parameter int unsigned AMOUNT_BLOCKS = 4 // указывает количество блоков для переупорядочивания байт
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
    input   logic   [USER_WIDTH-1:0]    s_axis_tuser_i, // сигнал не должен изменяться на всём протяжении пакета
    output  logic                       s_axis_tready_o,
    input   logic                       s_axis_tlast_i,

    // m_axis
    output  logic   [DATA_WIDTH-1:0]    m_axis_tdata_o,
    output  logic   [DATA_WIDTH/8-1:0]  m_axis_tstrb_o,
    output  logic   [DATA_WIDTH/8-1:0]  m_axis_tkeep_o,
    output  logic   [ID_WIDTH-1:0]      m_axis_tid_o,
    output  logic   [DEST_WIDTH-1:0]    m_axis_tdest_o,
    output  logic   [USER_WIDTH-1:0]    m_axis_tuser_o,
    input   logic                       m_axis_tready_i,
    output  logic                       m_axis_tlast_o

);

/***********************************************************************************************************************/
/*******************************************            Parameters       ***********************************************/
/***********************************************************************************************************************/
    localparam int unsigned STRB_WIDTH = DATA_WIDTH/8;
    localparam int unsigned KEEP_WIDTH = DATA_WIDTH/8;


    localparam int unsigned DATA_BYTE_WIDTH = DATA_WIDTH/8; // ширина шины данных в байтах
    localparam int unsigned SIZE_BLOCKS = DATA_BYTE_WIDTH/AMOUNT_BLOCKS; // размер одного блока (в байтах)
    localparam int unsigned STAGES = SIZE_BLOCKS; // количество ступеней, после прохождения которых байты в отдельных словах полностью встанут в нужные позиции


/***********************************************************************************************************************/
/*******************************************            Declaration      ***********************************************/
/***********************************************************************************************************************/

/***********************************************************************************************************************/
/*******************************************            Behavior         ***********************************************/
/***********************************************************************************************************************/

    generate
        // генерация каскадов, в которых происходит переупорядочивание байтов
        for(genvar i = 0; i < STAGES; i++) begin: stage_reordering // пробегаемся по отдельным ступеням перестановки
            logic [AMOUNT_BLOCKS-1:0][8*SIZE_BLOCKS-1:0] reorder_tdata_buffer; // буферы для перестановок tdata
            logic [AMOUNT_BLOCKS-1:0][SIZE_BLOCKS-1:0] reorder_tkeep_buffer; // буферы для перестановок tkeep

            if(i == 0) begin // инициализация входного регистра входными данными
                always_ff @(posedge axis_aclk_i) begin
                    reorder_tdata_buffer    <= s_axis_tdata_i;
                    reorder_tkeep_buffer    <= s_axis_tkeep_i & s_axis_tstrb_i;
                end
            end else begin
                for(genvar j = 0; j < AMOUNT_BLOCKS; j++) begin: byte_reordering // пробегаемся по блокам
                    for(genvar k = 0; k < SIZE_BLOCKS-1; k++) begin // пробегаемся по отдельным байтам в блоке
                        always_ff @(posedge axis_aclk_i) begin
                            reorder_tkeep_buffer[j] <= stage_reordering[i-1].reorder_tkeep_buffer[j]; // по умолчанию присваиваем значение предыдущего каскада
                            reorder_tdata_buffer[j] <= stage_reordering[i-1].reorder_tdata_buffer[j];
                            if(k == 0) begin
                                if(~stage_reordering[i-1].reorder_tkeep_buffer[j][k]) begin
                                    reorder_tkeep_buffer[j] <= {1'b0, stage_reordering[i-1].reorder_tkeep_buffer[j][SIZE_BLOCKS-1:1]};
                                    reorder_tdata_buffer[j] <= {8'h0, stage_reordering[i-1].reorder_tdata_buffer[j][8*SIZE_BLOCKS-1:8]};
                                end
                            end else begin
                                if(~stage_reordering[i-1].reorder_tkeep_buffer[j][k]) begin
                                    reorder_tkeep_buffer[j] <= {1'b0, stage_reordering[i-1].reorder_tkeep_buffer[j][SIZE_BLOCKS-1:k+1], stage_reordering[i-1].reorder_tkeep_buffer[j][k-1:0]};
                                    reorder_tdata_buffer[j] <= {8'h0, stage_reordering[i-1].reorder_tdata_buffer[j][8*SIZE_BLOCKS-1:8*(k+1)], stage_reordering[i-1].reorder_tdata_buffer[j][8*(k-1)+7:0]};
                                end
                            end
                        end                        
                    end
                end
            end
        end

        // генерация каскадов по объединению упорядоченных слов в единое выходное
        for(genvar t = 0; t <= $clog2(AMOUNT_BLOCKS); t++) begin: concat // пробегаемся по ступеням объединения
            // С каждой итерацией количество блоков уменьшается в два раза, а ширина увеличивается в два раза
            // logic [t-1:0][8*t*SIZE_BLOCKS-1:0] concat_tdata_buffer; // буферы для объединения tdata
            logic [AMOUNT_BLOCKS/2**(t+1)-1:0][2**(t+1)*SIZE_BLOCKS-1:0] concat_tkeep_buffer; // буферы для объединения tkeep. 
            
            if(t == 0) begin // первая ступень обрабатывается отдельно, т.к. связывается с предудыщим каскадом с переупорядочиванием
                for(genvar p = 0; p < AMOUNT_BLOCKS/2; p++) begin // пробегаемся по отдельным блокам в рамках одной ступени
                    logic [SIZE_BLOCKS-1:0][2*SIZE_BLOCKS-1:0] concat_tkeep_buffer_next; // комбинационная логика для мультиплексирования concat_tkeep_buffer
                    for(genvar q = 0; q < SIZE_BLOCKS; q++) begin // пробегаемся по байтам в рамках одного блока (интересна только нижняя половинка)
                        always_comb begin
                            if(q == 0) begin // если младший байт в младшем слове невалидный
                                if(~stage_reordering[STAGES-1].reorder_tkeep_buffer[2*p][q]) begin
                                    concat_tkeep_buffer_next[q] = {1'b0, stage_reordering[STAGES-1].reorder_tkeep_buffer[2*p+1], stage_reordering[STAGES-1].reorder_tkeep_buffer[2*p][SIZE_BLOCKS-1:1]};
                                end else begin
                                    concat_tkeep_buffer_next[q] = concat_tkeep_buffer_next[q+1];
                                end
                            end else if(q == SIZE_BLOCKS - 1) begin // если вдруг младшее слово полностью пустое
                                if(~stage_reordering[STAGES-1].reorder_tkeep_buffer[2*p][q]) begin
                                    concat_tkeep_buffer_next[q] = {{$bits(stage_reordering[STAGES-1].reorder_tkeep_buffer[2*p]){1'b0}}, stage_reordering[STAGES-1].reorder_tkeep_buffer[2*p+1]};
                                end else begin // если младшее слово полностью полное
                                    concat_tkeep_buffer_next[q] = {stage_reordering[STAGES-1].reorder_tkeep_buffer[2*p+1], stage_reordering[STAGES-1].reorder_tkeep_buffer[2*p]};
                                end
                            end else begin
                                if(~stage_reordering[STAGES-1].reorder_tkeep_buffer[2*p][q]) begin
                                    concat_tkeep_buffer_next[q] = {1'b0, stage_reordering[STAGES-1].reorder_tkeep_buffer[2*p+1], 
                                                                     stage_reordering[STAGES-1].reorder_tkeep_buffer[2*p][SIZE_BLOCKS-1:q+1],
                                                                     stage_reordering[STAGES-1].reorder_tkeep_buffer[2*p][q-1:0]};
                                end else begin
                                    concat_tkeep_buffer_next[q] = concat_tkeep_buffer_next[q+1];
                                end
                            end
                        end
                        if(q == SIZE_BLOCKS - 1) begin
                            always_ff @(posedge axis_aclk_i) begin
                                concat_tkeep_buffer[p] <= concat_tkeep_buffer_next[0];
                            end
                        end
                    end
                end
            end else begin
                for(genvar p = 0; p < AMOUNT_BLOCKS/2**(t+1); p++) begin // пробегаемся по отдельным блокам в рамках одной ступени
                    logic [(2**t)*SIZE_BLOCKS-1:0][2*2**t*SIZE_BLOCKS-1:0] concat_tkeep_buffer_next; // комбинационная логика для мультиплексирования concat_tkeep_buffer
                    for(genvar q = 0; q < (2**t)*SIZE_BLOCKS; q++) begin // пробегаемся по байтам в рамках одного блока (интересна только нижняя половинка)
                        always_comb begin
                            if(q == 0) begin // если младший байт в младшем слове невалидный
                                if(~concat[t-1].concat_tkeep_buffer[2*p][q]) begin
                                    concat_tkeep_buffer_next[q] = {1'b0, concat[t-1].concat_tkeep_buffer[2*p+1], concat[t-1].concat_tkeep_buffer[2*p][2**t*SIZE_BLOCKS-1:1]};
                                end else begin
                                    concat_tkeep_buffer_next[q] = concat_tkeep_buffer_next[q+1];
                                end
                            end else if(q == (2**t)*SIZE_BLOCKS - 1) begin // если вдруг младшее слово полностью пустое
                                if(~concat[t-1].concat_tkeep_buffer[2*p][q]) begin
                                    concat_tkeep_buffer_next[q] = {{$bits(concat[t-1].concat_tkeep_buffer[2*p]){1'b0}}, concat[t-1].concat_tkeep_buffer[2*p+1]};
                                end else begin
                                    concat_tkeep_buffer_next[q] = {concat[t-1].concat_tkeep_buffer[2*p+1], concat[t-1].concat_tkeep_buffer[2*p]};
                                end
                            end else begin
                                if(~concat[t-1].concat_tkeep_buffer[2*p][q]) begin
                                    concat_tkeep_buffer_next[q] = {1'b0, concat[t-1].concat_tkeep_buffer[2*p+1], 
                                                                         concat[t-1].concat_tkeep_buffer[2*p][2**t*SIZE_BLOCKS-1:q+1],
                                                                         concat[t-1].concat_tkeep_buffer[2*p][q-1:0]};
                                end else begin
                                    concat_tkeep_buffer_next[q] = concat_tkeep_buffer_next[q+1];
                                end
                            end
                        end
                        if(q == SIZE_BLOCKS - 1) begin
                            always_ff @(posedge axis_aclk_i) begin
                                concat_tkeep_buffer[p] <= concat_tkeep_buffer_next[0];
                            end
                        end
                    end
                end
            end
        end
    endgenerate

    assign m_axis_tkeep_o = concat[AMOUNT_BLOCKS/2-1].concat_tkeep_buffer;

    // assign m_axis_tdata_o = stage_reordering[STAGES-1].reorder_tdata_buffer;
endmodule