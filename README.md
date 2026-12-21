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
| M2 | CRC32 (VHDL, 8 bit/clk) + MAC RX/TX | In progress (CRC32 done, MAC RX in progress) |
| M3 | IPv4/UDP parser + UDP echo | Planned |
| M4 | Run on board, PC ping-pong via Python | Planned |
| M5 | Trigger, latency counter, cut-through | Planned |

## Layout

```
rtl/   async_fifo.sv, crc32_byte.vhd, crc32_eth.vhd, mac_rx_mii.sv (WIP)
tb/    tb_async_fifo.sv
```

## Notes
- `async_fifo.sv`: dual-clock FIFO with Gray-coded pointers and 2-FF synchronizers (CDC).
- `crc32_byte.vhd` / `crc32_eth.vhd`: Ethernet CRC-32, one byte per clock, generic polynomial.
- `mac_rx_mii.sv`: MII receive path, work in progress.
