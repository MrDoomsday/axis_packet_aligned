onerror {resume}
quietly WaveActivateNextPane {} 0
add wave -noupdate /apa_tb/DUT/axis_aclk_i
add wave -noupdate /apa_tb/DUT/axis_aresetn_i
add wave -noupdate -expand -group s_axis /apa_tb/DUT/s_axis_tvalid_i
add wave -noupdate -expand -group s_axis /apa_tb/DUT/s_axis_tdata_i
add wave -noupdate -expand -group s_axis /apa_tb/DUT/s_axis_tstrb_i
add wave -noupdate -expand -group s_axis /apa_tb/DUT/s_axis_tkeep_i
add wave -noupdate -expand -group s_axis /apa_tb/DUT/s_axis_tid_i
add wave -noupdate -expand -group s_axis /apa_tb/DUT/s_axis_tdest_i
add wave -noupdate -expand -group s_axis /apa_tb/DUT/s_axis_tuser_i
add wave -noupdate -expand -group s_axis /apa_tb/DUT/s_axis_tlast_i
add wave -noupdate -expand -group m_axis /apa_tb/DUT/m_axis_tvalid_o
add wave -noupdate -expand -group m_axis /apa_tb/DUT/m_axis_tdata_o
add wave -noupdate -expand -group m_axis /apa_tb/DUT/m_axis_tstrb_o
add wave -noupdate -expand -group m_axis /apa_tb/DUT/m_axis_tkeep_o
add wave -noupdate -expand -group m_axis /apa_tb/DUT/m_axis_tid_o
add wave -noupdate -expand -group m_axis /apa_tb/DUT/m_axis_tdest_o
add wave -noupdate -expand -group m_axis /apa_tb/DUT/m_axis_tuser_o
add wave -noupdate -expand -group m_axis /apa_tb/DUT/m_axis_tlast_o
add wave -noupdate -expand -group debug /apa_tb/DUT/tvalid_pipeline
add wave -noupdate -expand -group debug /apa_tb/DUT/tlast_pipeline
add wave -noupdate -expand -group debug /apa_tb/DUT/tid_pipeline
add wave -noupdate -expand -group debug /apa_tb/DUT/tdest_pipeline
add wave -noupdate -expand -group debug /apa_tb/DUT/tuser_pipeline
TreeUpdate [SetDefaultTree]
WaveRestoreCursors {{Cursor 1} {0 ns} 0}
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
configure wave -timelineunits ns
update
WaveRestoreZoom {0 ns} {4697 ns}
