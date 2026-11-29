onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate /axis_tkeep_compact_tb/DUT/aclk
add wave -noupdate /axis_tkeep_compact_tb/DUT/aresetn
add wave -noupdate -expand -group s_axis /axis_tkeep_compact_tb/DUT/s_tdata
add wave -noupdate -expand -group s_axis /axis_tkeep_compact_tb/DUT/s_tkeep
add wave -noupdate -expand -group s_axis /axis_tkeep_compact_tb/DUT/s_tvalid
add wave -noupdate -expand -group s_axis /axis_tkeep_compact_tb/DUT/s_tlast
add wave -noupdate -expand -group s_axis /axis_tkeep_compact_tb/DUT/s_tready
add wave -noupdate -expand -group m_axis /axis_tkeep_compact_tb/DUT/m_tdata
add wave -noupdate -expand -group m_axis /axis_tkeep_compact_tb/DUT/m_tkeep
add wave -noupdate -expand -group m_axis /axis_tkeep_compact_tb/DUT/m_tvalid
add wave -noupdate -expand -group m_axis /axis_tkeep_compact_tb/DUT/m_tlast
add wave -noupdate -expand -group m_axis /axis_tkeep_compact_tb/DUT/m_tready
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/state
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/acc_data
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/acc_bytes
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/out_valid
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/out_data
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/out_keep
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/out_last
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/keep_mask
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/masked_tdata
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/beat_n
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/combined
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/combined_bytes
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/emit_full
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/emit_partial
add wave -noupdate -expand -group internal /axis_tkeep_compact_tb/DUT/accept
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {0 ps} 0}
quietly wave cursor active 0
configure wave -namecolwidth 150
configure wave -valuecolwidth 100
configure wave -justifyvalue left
configure wave -signalnamewidth 1
configure wave -snapdistance 10
configure wave -datasetprefix 0
configure wave -rowmargin 4
configure wave -childrowmargin 2
configure wave -gridoffset 0
configure wave -gridperiod 1
configure wave -griddelta 40
configure wave -timeline 0
configure wave -timelineunits ps
update
WaveRestoreZoom {0 ps} {4076 ps}
