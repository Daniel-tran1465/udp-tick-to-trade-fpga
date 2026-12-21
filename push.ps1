# Run in PowerShell inside this folder. Needs git (and optionally gh).
git init -b main
git add .
git commit -m "Add async FIFO, CRC32 (VHDL), MAC RX WIP and testbench"
# Option A: GitHub CLI
#   gh repo create udp-tick-to-trade-fpga --public --source . --push
# Option B: create empty repo on github.com first, then:
#   git remote add origin https://github.com/Daniel-tran1465/udp-tick-to-trade-fpga.git
#   git push -u origin main
