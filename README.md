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

## Packet pipeline work in progress

`dut/pkt_rx_framer.sv` is a standalone 32-bit stream framing stage; it is not
yet connected to `packet_capture`. Input `tuser[0]` marks SOP and `tuser[1]`
indicates an upstream CRC error. Output `tuser[0]` marks SOP, and bits 1, 2,
and 3 report accumulated CRC, MTU, and framing errors respectively. Error
flags on the final beat describe the complete packet. MTU is measured in
valid bytes and sampled at the beginning of a packet.

Non-final beats must have all four keep bits set; final beats must use a
nonzero, contiguous mask starting at bit 0. Oversize packets continue through
the stage marked as bad, subject to downstream backpressure. An unexpected SOP
closes the preceding packet with a zero-keep, last-marked error beat before
accepting the new packet. Downstream logic must treat that beat as an abort,
not packet data. A missing EOP cannot be detected until another SOP arrives.

`tb/packet/pkt_rx_framer_tb.sv` is a standalone self-checking simulation for
the framer. Compile it together with `dut/pkt_rx_framer.sv` and run the
`pkt_rx_framer_tb` top.

### Parser

`dut/pkt_parser.sv` accepts the framer's stream and forwards it unchanged
through a one-beat output register. It produces one separately handshaken
descriptor per accepted final beat. Descriptors remain stable until
`desc_valid && desc_ready`; a pending descriptor can stall the next packet's
final input beat. When both outputs are ready, input accepts one beat per
cycle, including across packet boundaries. A descriptor can be accepted before
its final data beat leaves the output register; a downstream FIFO must account
for this ordering.

The descriptor contains packet length (saturating at 131071 bytes), Ethernet
addresses and EtherType, up to two outer-to-inner VLAN IDs, IP version and
addresses, IP protocol, TCP/UDP ports, flow hash, and status flags. IPv4
addresses occupy the low 32 bits of the 128-bit IP fields. The parser handles
802.1Q and 802.1ad tags and IPv4 IHL values from 5 through 15. It verifies
the entire IPv4 header checksum, including options, and requires the declared
IP length to fit within the received frame; Ethernet padding is allowed.
IPv6 parsing covers the base header only. IPv4 fragments, IPv6 extension
headers, and more than two VLAN tags set `desc_unsupported`; they are not
assigned a flow hash. Truncated or inconsistent IP headers and incomplete
TCP/UDP port fields set `desc_malformed`. This parser extracts ports only:
it does not validate complete TCP/UDP headers or transport checksums.

`desc_flow_valid` is set for complete, unfragmented IPv4 or base-header IPv6
TCP/UDP tuples with no parser-detected malformed or IPv4 checksum error.
Ingress CRC, MTU, and framing errors are passed independently in
`desc_ingress_errors[2:0]` and do not clear `desc_flow_valid`; downstream
logic must check both. A zero-keep terminal abort from the framer contributes
no bytes and carries the framing error into the descriptor.

The 32-bit flow hash uses Toeplitz over network-order source IP, destination
IP, protocol byte, source port, and destination port, in that order. The
fixed 44-byte key, in hexadecimal, is:

```
6d5a56da255b0ec24167253d43a38fb0d0ca2bcbae7b30b477cb2da38030f20c6a42b73bbeac01fa6d5a56da
```

This explicit five-tuple layout includes the protocol byte and is not
necessarily compatible with a NIC's RSS tuple layout. The standalone
`tb/packet/pkt_parser_tb.sv` test compiles with `dut/pkt_parser.sv` and runs
as top `pkt_parser_tb`.

### Store-and-forward FIFO

`dut/pkt_sfb_fifo.sv` stores packet beats speculatively and publishes data and
its descriptor only after both the final beat and the descriptor/verdict have
been accepted. A classifier supplies `s_desc_drop` alongside the descriptor;
the FIFO samples the decision on `s_desc_valid && s_desc_ready`. The caller
must include parser and ingress errors in this decision when those packets are
to be dropped. The FIFO does not interpret descriptor bits.

The descriptor may arrive before, with, or after the final data beat. If it is
late, the following packet is stalled until the descriptor arrives. On a drop,
the speculative write pointer is rolled back in one cycle once both inputs
have arrived. If data RAM fills, the FIFO drains the remainder without further
writes and reports a single `drop_fifo_full` pulse after the packet and its
descriptor are received. A full descriptor FIFO also causes a full-drop.
Classifier drops generate `drop_filtered` instead; if data overflow was
detected earlier, the full-drop takes precedence. These pulses are intended
for downstream telemetry counters; `drop_desc_data` supplies the associated
descriptor while either pulse is asserted.

The defaults are 8192 data beats, 16 descriptors, and a 494-bit opaque
descriptor. Both depths are parameters and must be powers of two of at least
two. The data RAM has a synchronous read and independent write; actual FPGA
RAM mapping and timing depend on synthesis. A read-side output register is
additional to the configured data RAM depth. When RAM is full at the start of
a cycle, the current packet is dropped even if a read occurs in that cycle;
this avoids device-dependent same-address read/write behavior.

Data and descriptor outputs are independently handshaken and can arrive in
either order. Consumers must pair them by packet order and handle backpressure
on each interface. Data from a packet is never output before commit. Once
committed data is queued, the read side can emit a beat per cycle without
bubbles between packets; an empty queue incurs the synchronous RAM read
latency.

To pack the current parser descriptor into the default FIFO width, concatenate
these `desc_` outputs in this order, most significant field first:
`length`, `dst_mac`, `src_mac`, `ether_type`, `vlan_count`, `outer_vid`,
`inner_vid`, `ip_version`, `src_ip`, `dst_ip`, `ip_protocol`, `src_port`,
`dst_port`, `flow_hash`, `flow_valid`, `checksum_error`, `malformed`,
`unsupported`, and `ingress_errors`. The corresponding unpacking must use
the same order.

`tb/packet/pkt_sfb_fifo_tb.sv` is a standalone self-checking simulation for
the FIFO. Compile it together with `dut/pkt_sfb_fifo.sv` and run the
`pkt_sfb_fifo_tb` top. The classifier, CSR interface, and complete pipeline
integration are not implemented yet.
