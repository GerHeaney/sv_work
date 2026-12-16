# Adder UVM example

Run the random or corner test from this directory:

```bash
./run.sh adder_base_test 1
./run.sh adder_corner_test 1
./run.sh packet_base_test 1
./run.sh packet_protocol_test 1
./run.sh ethernet_unusual_test 1
```

The packet test streams 32-bit beats with SOP/EOP framing and a 4-bit byte
keep mask. The DUT retains up to 9,216 packet bytes and reports each completed
packet's length. For Ethernet packets, it also extracts source/destination
MACs, EtherType, IP version, and next-layer protocol. The classification
status is `0` for non-IP, `1` for valid IPv4, `2` for valid IPv6, and `3` for
an IP frame with inconsistent version or length fields.

Each run writes accepted DUT inputs and outputs to `adder.log` as CSV. Select
another file with the third argument:

```bash
./run.sh adder_base_test 1 adder_base_seed_1.csv
```

`run.sh` uses the installed Windows Questa executable through WSL. Update
`Q` in the script if Questa is installed elsewhere.

The testbench is organized by DUT under `tb/adder/` and `tb/packet/`. Each
subtree has its own `agent/`, `sequences/`, `env/`, and `tests/` directory.
Shared infrastructure is under `tb/common/`.

- `dut/adder.sv`: 8-bit adder with a parameterized, 32-entry internal result FIFO.
- `dut/packet_capture.sv`: independent 32-bit packet capture DUT with length reporting.
- `tb/adder/`: adder interface and UVM files.
- `tb/packet/`: packet interface and UVM files.
- `tb/common/logger/`: reusable logging base class.
- `tb/common/packet/`: protocol-neutral base packet transaction.
- `tb/common/packet/packet_interfaces.svh`: build, serialize, parse, and validate contracts.
- `tb/common/packet/ethernet_packet.svh`: Ethernet header and composed packet.
- `tb/common/packet/ipv4_packet.svh`: IPv4 header and packet with checksum generation.
- `tb/common/packet/ipv6_packet.svh`: IPv6 header and packet.
- `tb/common/packet/packet_factory.svh`: Ethernet/IP parser and protocol selector.
- `tb/common/env/`: combined top-level environment only.
- `tb/tb_pkg.sv`: imports UVM and includes the class files in dependency order.
- `tb/top.sv`: clock, reset, DUT and UVM setup.

The class files are included by the package, not compiled separately. To add
a class, place its `.svh` file in the appropriate directory and add an include
to `tb_pkg.sv` after the types it depends on. For a new directory, also add
it to the `+incdir+` argument in `run.sh`. Keep the interface compiled before
the package and the package before `top.sv`.

The current simulator uses UVM 1.1d and does not have a license for
`randomize()` or covergroups, so the example uses `$urandom` and manual
coverage bins instead.

The adder accepts transactions on `in_valid && in_ready`. `in_ready` drops
while the FIFO is full, so the driver stalls until storage becomes available.
