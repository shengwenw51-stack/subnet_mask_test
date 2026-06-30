#!/bin/bash

# Ensure the script is run as root
if [ "$EUID" -ne 0 ]; then 
  echo "Error: Please run this script with sudo!"
  exit 1
fi

echo "=================================================="
echo " 1. Create Network Namespaces"
echo "=================================================="
ip netns add router
ip netns add ns-a1
ip netns add ns-b1
ip netns add ns-b2

echo "=================================================="
echo " 2. Create VETH Pairs (Virtual Ethernet Cables)"
echo "=================================================="
# Connect Device A1 to Router
ip link add veth-a1 type veth peer name veth-a1-rt
ip link set veth-a1 netns ns-a1
ip link set veth-a1-rt netns router

# Connect Device B1 to Router
ip link add veth-b1 type veth peer name veth-b1-rt
ip link set veth-b1 netns ns-b1
ip link set veth-b1-rt netns router

# Connect Device B2 to Router
ip link add veth-b2 type veth peer name veth-b2-rt
ip link set veth-b2 netns ns-b2
ip link set veth-b2-rt netns router

echo "=================================================="
echo " 3. Configure IP Addresses and Bring Interfaces UP"
echo "=================================================="
# ------------------ Router Configuration ------------------
# [Subnet A] Direct Interface Setup
ip netns exec router ip addr add 10.0.1.1/24 dev veth-a1-rt
ip netns exec router ip link set veth-a1-rt up

# [Subnet B] Virtual Bridge (Switch) Setup
ip netns exec router ip link add br0 type bridge
ip netns exec router ip link set br0 up

# Bring up the interfaces inside Router namespace
ip netns exec router ip link set veth-b1-rt up
ip netns exec router ip link set veth-b2-rt up

# Connect both interfaces to the Bridge (Master)
ip netns exec router ip link set veth-b1-rt master br0
ip netns exec router ip link set veth-b2-rt master br0

# Assign the Default Gateway IP to the Bridge itself
ip netns exec router ip addr add 10.0.2.1/24 dev br0

# ------------------ Device A1 Configuration ------------------
ip netns exec ns-a1 ip addr add 10.0.1.10/24 dev veth-a1
ip netns exec ns-a1 ip link set veth-a1 up
ip netns exec ns-a1 ip route add default via 10.0.1.1

# ------------------ Device B1 Configuration ------------------
ip netns exec ns-b1 ip addr add 10.0.2.10/24 dev veth-b1
ip netns exec ns-b1 ip link set veth-b1 up
ip netns exec ns-b1 ip route add default via 10.0.2.1

# ------------------ Device B2 Configuration ------------------
ip netns exec ns-b2 ip addr add 10.0.2.20/24 dev veth-b2
ip netns exec ns-b2 ip link set veth-b2 up
ip netns exec ns-b2 ip route add default via 10.0.2.1

echo "=================================================="
echo " 4. Enable IP Forwarding inside Router Namespace"
echo "=================================================="
ip netns exec router sysctl -w net.ipv4.ip_forward=1

echo "=================================================="
echo " Lab Environment Setup Complete!"
echo "=================================================="
echo "Verification Commands to Run:"
echo "  1. Same Subnet (1 Hop / Direct):"
echo "     sudo ip netns exec ns-b1 traceroute -n 10.0.2.20"
echo ""
echo "  2. Cross Subnet (2 Hops / Routed):"
echo "     sudo ip netns exec ns-a1 traceroute -n 10.0.2.10"
echo ""
echo "To clean up and delete the lab:"
echo "  sudo ip netns del router && sudo ip netns del ns-a1 && sudo ip netns del ns-b1 && sudo ip netns del ns-b2"
