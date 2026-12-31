# Clock: change 40.000 to 8.000 to look for Fmax
create_clock -name rx_clk -period 8.000 [get_ports rx_clk]
create_clock -name tx_clk -period 8.000 [get_ports tx_clk]

# CDC: bound the delay between the two clocks
set_max_delay -datapath_only -from [get_clocks rx_clk] -to [get_clocks tx_clk] 40.000
set_max_delay -datapath_only -from [get_clocks tx_clk] -to [get_clocks rx_clk] 40.000

# Gray bits must arrive close together
# (bit 4 of the Gray and binary pointers is identical, so Vivado may merge them)
set_bus_skew -from [get_cells -hier -filter {NAME =~ *async_fifo_inst/wgray_reg* || NAME =~ *async_fifo_inst/wbin_reg?4?}] -to [get_cells -hier -filter {NAME =~ *async_fifo_inst/wgray_r1_reg*}] 40.000
set_bus_skew -from [get_cells -hier -filter {NAME =~ *async_fifo_inst/rgray_reg* || NAME =~ *async_fifo_inst/rbin_reg?4?}] -to [get_cells -hier -filter {NAME =~ *async_fifo_inst/rgray_w1_reg*}] 40.000

# Synchronizer FFs
set_property ASYNC_REG TRUE [get_cells -hier -filter {NAME =~ *wgray_r?_reg* || NAME =~ *rgray_w?_reg* || NAME =~ *rst_sync_*/q1_reg* || NAME =~ *rst_sync_*/srst_n_reg*}]

# Raw reset
set_false_path -from [get_ports rst_n]