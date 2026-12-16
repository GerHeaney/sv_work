package tb_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // Common infrastructure
  `include "packet_interfaces.svh"
  `include "base_logger.svh"
  `include "base_packet.svh"
  `include "ipv4_packet.svh"
  `include "ipv6_packet.svh"
  `include "ethernet_packet.svh"
  `include "packet_factory.svh"

  // Adder agent
  `include "adder_item.svh"
  `include "adder_base_seq.svh"
  `include "adder_corner_seq.svh"
  `include "adder_driver.svh"
  `include "adder_monitor.svh"
  `include "adder_agent.svh"

  // Adder environment
  `include "adder_scoreboard.svh"
  `include "adder_coverage.svh"
  `include "adder_logger.svh"
  `include "adder_env.svh"

  // Packet agent
  `include "packet_item.svh"
  `include "packet_base_seq.svh"
  `include "packet_protocol_seq.svh"
  `include "ethernet_unusual_seq.svh"
  `include "packet_driver.svh"
  `include "packet_monitor.svh"
  `include "packet_agent.svh"

  // Packet environment
  `include "packet_scoreboard.svh"
  `include "packet_env.svh"

  // Combined environment
  `include "tb_env.svh"

  // Tests
  `include "adder_base_test.svh"
  `include "adder_corner_test.svh"
  `include "addr_alive_test.svh"
  `include "packet_base_test.svh"
  `include "packet_protocol_test.svh"
  `include "ethernet_unusual_test.svh"
endpackage
