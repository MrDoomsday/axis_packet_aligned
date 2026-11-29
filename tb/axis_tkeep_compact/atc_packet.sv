class atc_packet #(
    parameter int unsigned SYMBOL_WIDTH = 8
);

    function new();
    endfunction

    rand int unsigned size;
    rand logic [SYMBOL_WIDTH-1:0] data[];

    constraint c_size {
        size > 0;
    }

    constraint c_data {
        solve size before data;
        data.size() == size;
    };


endclass