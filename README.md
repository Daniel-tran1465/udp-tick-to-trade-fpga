# Low-Latency UDP Tick-to-Trade on Artix-7 (WIP)

FPGA design that receives a UDP price packet, compares it against a threshold, and returns a buy order, with a cycle-accurate latency counter.

```
PHY (MII 100M) -> MAC RX + CRC32 -> async FIFO -> IPv4/UDP parser -> trigger -> order builder -> async FIFO -> MAC TX -> PHY
```

Target board: Digilent Arty A7-35T (Artix-7). Tools: Vivado, SystemVerilog + VHDL (CRC32), Python (scapy) for golden models.

## Status

| Milestone | Scope | State |
| --- | --- | --- |
| M1 | Async FIFO (Gray pointers) + self-checking random testbench | Done |
| M2 | CRC32 (VHDL, 8 bit/clk) + MAC RX/TX (MII) | Done |
| M3 | IPv4/UDP parser + UDP echo | In progress (udp_rx_parser.sv) |
| M4 | Run on board, PC ping-pong via Python | Planned |
| M5 | Trigger, latency counter, cut-through | Planned |

## Layout

```
rtl/          async_fifo.sv, crc32_byte.vhd, crc32_eth.vhd, mac_rx_mii.sv, mac_tx_mii.sv, udp_rx_parser.sv, udp_echo.sv, udp_echo_top.sv, rst_sync.sv, price_trigger.sv, order_builder.sv
tb/          tb_async_fifo.sv, tb_udp_echo_top.sv (+ .mem vectors from a Python golden model, read from the working dir)
constraints/ timing.xdc
```

## Notes
- `async_fifo.sv`: dual-clock FIFO with Gray-coded pointers and 2-FF synchronizers (CDC).
- `crc32_byte.vhd` / `crc32_eth.vhd`: Ethernet CRC-32, one byte per clock, generic polynomial.
- `mac_rx_mii.sv`: MII receive path, byte stream out (`m_data/m_valid/m_sof/m_eof/m_good`); FCS stays in the stream to keep latency low.
- `mac_tx_mii.sv`: MII transmit path with valid/ready input, preamble + SFD, zero padding to 60 bytes, FCS, 24-nibble IFG.
