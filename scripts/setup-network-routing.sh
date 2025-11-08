#!/bin/bash
# Network routing setup script for Raspberry Pi
# Configures eth0 (WAN) -> Docker -> eth1 (LAN) routing

set -e

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
WAN_INTERFACE="eth0"
LAN_INTERFACE="eth1"
LAN_NETWORK="192.168.2.0/24"
GATEWAY_IP="192.168.2.1"

echo -e "${GREEN}========================================"
echo "HomeguardGuard Network Routing Setup"
echo -e "========================================${NC}"

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Error: This script must be run as root${NC}"
    echo "Please run: sudo $0"
    exit 1
fi

# Check if interfaces exist
echo "[Check] Verifying network interfaces..."
if ! ip link show "${WAN_INTERFACE}" >/dev/null 2>&1; then
    echo -e "${RED}Error: WAN interface ${WAN_INTERFACE} not found${NC}"
    echo "Available interfaces:"
    ip link show
    exit 1
fi

if ! ip link show "${LAN_INTERFACE}" >/dev/null 2>&1; then
    echo -e "${RED}Error: LAN interface ${LAN_INTERFACE} not found${NC}"
    echo "Available interfaces:"
    ip link show
    exit 1
fi

echo -e "${GREEN}✓ Network interfaces verified${NC}"

# Enable IP forwarding
echo "[Config] Enabling IP forwarding..."
echo 1 > /proc/sys/net/ipv4/ip_forward

# Make IP forwarding persistent
if ! grep -q "^net.ipv4.ip_forward=1" /etc/sysctl.conf; then
    echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf
    echo -e "${GREEN}✓ IP forwarding enabled (persistent)${NC}"
else
    echo -e "${GREEN}✓ IP forwarding already enabled${NC}"
fi

# Configure LAN interface
echo "[Config] Configuring LAN interface ${LAN_INTERFACE}..."

# Set static IP on LAN interface
ip addr flush dev "${LAN_INTERFACE}"
ip addr add "${GATEWAY_IP}/24" dev "${LAN_INTERFACE}"
ip link set "${LAN_INTERFACE}" up

echo -e "${GREEN}✓ LAN interface configured with IP ${GATEWAY_IP}${NC}"

# Setup iptables for routing through Docker
echo "[IPTables] Setting up routing rules..."

# Flush existing rules in relevant chains
iptables -t nat -F PREROUTING 2>/dev/null || true
iptables -t nat -F POSTROUTING 2>/dev/null || true
iptables -F FORWARD 2>/dev/null || true

# Set default FORWARD policy to DROP (for security)
iptables -P FORWARD DROP

# Allow established and related connections
iptables -A FORWARD -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT

# Allow forwarding from LAN to WAN
iptables -A FORWARD -i "${LAN_INTERFACE}" -o "${WAN_INTERFACE}" -j ACCEPT

# Enable NAT/Masquerading on WAN interface
iptables -t nat -A POSTROUTING -o "${WAN_INTERFACE}" -j MASQUERADE

# Redirect HTTP traffic to HomeguardGuard captive portal (port 8081)
# This allows the captive portal to intercept web requests
iptables -t nat -A PREROUTING -i "${LAN_INTERFACE}" -p tcp --dport 80 -j REDIRECT --to-port 8081

# Allow SSH, VNC, and Web management access (preserve management access)
iptables -A FORWARD -p tcp --dport 22 -j ACCEPT   # SSH
iptables -A FORWARD -p tcp --dport 5900 -j ACCEPT # VNC
iptables -A FORWARD -p tcp --dport 8081 -j ACCEPT # Web UI

echo -e "${GREEN}✓ Basic routing rules configured${NC}"

# Save iptables rules
echo "[IPTables] Saving iptables rules..."
if command -v iptables-save >/dev/null 2>&1; then
    iptables-save > /etc/iptables/rules.v4 2>/dev/null || mkdir -p /etc/iptables && iptables-save > /etc/iptables/rules.v4
    echo -e "${GREEN}✓ iptables rules saved${NC}"
fi

# Install iptables-persistent for automatic rule loading
if ! dpkg -l | grep -q iptables-persistent; then
    echo "[Install] Installing iptables-persistent..."
    DEBIAN_FRONTEND=noninteractive apt-get install -y iptables-persistent
    echo -e "${GREEN}✓ iptables-persistent installed${NC}"
fi

# Display current configuration
echo ""
echo -e "${GREEN}========================================"
echo "Network Configuration Summary"
echo -e "========================================${NC}"
echo "WAN Interface: ${WAN_INTERFACE}"
echo "LAN Interface: ${LAN_INTERFACE}"
echo "Gateway IP:    ${GATEWAY_IP}"
echo "LAN Network:   ${LAN_NETWORK}"
echo ""
echo "IP Forwarding: $(cat /proc/sys/net/ipv4/ip_forward)"
echo ""
echo "Interface Details:"
ip addr show "${WAN_INTERFACE}" | grep -E "inet |link"
ip addr show "${LAN_INTERFACE}" | grep -E "inet |link"
echo ""
echo -e "${GREEN}✓ Network routing setup complete${NC}"
echo ""
echo "Note: HomeguardGuard Docker container will manage detailed"
echo "      traffic filtering rules via iptables HOMEGUARD_* chains"
echo ""
echo -e "${YELLOW}Next steps:${NC}"
echo "1. Ensure TP-Link Deco M5 is connected to ${LAN_INTERFACE}"
echo "2. Configure Deco M5 in Access Point mode"
echo "3. Start HomeguardGuard: docker-compose up -d"
