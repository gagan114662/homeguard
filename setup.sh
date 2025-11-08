#!/bin/bash
# HomeguardGuard Raspberry Pi Setup Script
# One-command installation and configuration
# Usage: sudo ./setup.sh

set -e

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Banner
echo -e "${CYAN}"
cat << "EOF"
╔═══════════════════════════════════════════════════════════╗
║                                                           ║
║       HomeguardGuard Raspberry Pi Setup                  ║
║       Dockerized Network Router with Failover            ║
║                                                           ║
╚═══════════════════════════════════════════════════════════╝
EOF
echo -e "${NC}"

# Configuration
INSTALL_DIR="/opt/homeguard"
REPO_URL="https://github.com/GetFoolish/homeguard.git"
BRANCH="dockerized-homeguard"
WAN_INTERFACE="eth0"
LAN_INTERFACE="eth1"

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Error: This script must be run as root${NC}"
    echo "Please run: sudo ./setup.sh"
    exit 1
fi

echo -e "${GREEN}[1/10] Checking system requirements...${NC}"

# Check if running on Raspberry Pi
if [ ! -f /proc/device-tree/model ]; then
    echo -e "${YELLOW}Warning: This doesn't appear to be a Raspberry Pi${NC}"
    read -p "Continue anyway? (y/N) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
else
    echo "Detected: $(cat /proc/device-tree/model)"
fi

# Verify network interfaces
echo -e "${GREEN}[2/10] Verifying network interfaces...${NC}"
if ! ip link show "${WAN_INTERFACE}" >/dev/null 2>&1; then
    echo -e "${RED}Error: WAN interface ${WAN_INTERFACE} not found${NC}"
    echo "Available interfaces:"
    ip link show | grep -E "^[0-9]+:" | awk '{print $2}'
    exit 1
fi

if ! ip link show "${LAN_INTERFACE}" >/dev/null 2>&1; then
    echo -e "${RED}Error: LAN interface ${LAN_INTERFACE} not found${NC}"
    echo "Available interfaces:"
    ip link show | grep -E "^[0-9]+:" | awk '{print $2}'
    exit 1
fi

echo -e "${GREEN}✓ Network interfaces verified${NC}"

# Update system
echo -e "${GREEN}[3/10] Updating system packages...${NC}"
apt-get update -qq
apt-get upgrade -y -qq

# Install required packages
echo -e "${GREEN}[4/10] Installing dependencies...${NC}"
apt-get install -y -qq \
    git \
    docker.io \
    docker-compose \
    iptables \
    iptables-persistent \
    curl \
    net-tools \
    iproute2 \
    iputils-ping

# Enable and start Docker
echo -e "${GREEN}[5/10] Configuring Docker...${NC}"
systemctl enable docker
systemctl start docker

# Add current user to docker group (if not root)
if [ -n "$SUDO_USER" ]; then
    usermod -aG docker "$SUDO_USER"
    echo -e "${GREEN}✓ Added $SUDO_USER to docker group${NC}"
fi

# Clone or update repository
echo -e "${GREEN}[6/10] Setting up HomeguardGuard repository...${NC}"
if [ -d "${INSTALL_DIR}" ]; then
    echo -e "${YELLOW}Directory ${INSTALL_DIR} already exists${NC}"
    read -p "Remove and re-clone? (y/N) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -rf "${INSTALL_DIR}"
    else
        echo "Using existing directory"
        cd "${INSTALL_DIR}"
        git fetch origin
        git checkout "${BRANCH}"
        git pull origin "${BRANCH}"
    fi
fi

if [ ! -d "${INSTALL_DIR}" ]; then
    echo "Cloning repository..."
    git clone -b "${BRANCH}" "${REPO_URL}" "${INSTALL_DIR}"
fi

cd "${INSTALL_DIR}"
echo -e "${GREEN}✓ Repository ready at ${INSTALL_DIR}${NC}"

# Make scripts executable
echo -e "${GREEN}[7/10] Setting up scripts...${NC}"
chmod +x scripts/*.sh
chmod +x docker-entrypoint.sh
chmod +x setup.sh
echo -e "${GREEN}✓ Scripts configured${NC}"

# Setup network routing
echo -e "${GREEN}[8/10] Configuring network routing...${NC}"
./scripts/setup-network-routing.sh

# Install systemd service for failover monitor
echo -e "${GREEN}[9/10] Installing failover monitor service...${NC}"
cp systemd/homeguard-failover.service /etc/systemd/system/
systemctl daemon-reload
systemctl enable homeguard-failover.service
echo -e "${GREEN}✓ Failover monitor service installed${NC}"

# Build and start Docker container
echo -e "${GREEN}[10/10] Building and starting HomeguardGuard...${NC}"
docker-compose build
docker-compose up -d

# Wait for container to be healthy
echo "Waiting for HomeguardGuard to start..."
sleep 10

# Check if container is running
if docker ps | grep -q homeguard; then
    echo -e "${GREEN}✓ HomeguardGuard container is running${NC}"
else
    echo -e "${RED}✗ HomeguardGuard container failed to start${NC}"
    echo "Check logs with: docker-compose logs"
    exit 1
fi

# Start failover monitor
echo "Starting failover monitor..."
systemctl start homeguard-failover.service

# Display status
echo ""
echo -e "${GREEN}╔═══════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║                                                           ║${NC}"
echo -e "${GREEN}║               Setup Complete! ✓                           ║${NC}"
echo -e "${GREEN}║                                                           ║${NC}"
echo -e "${GREEN}╚═══════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${CYAN}Installation Summary:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo -e "Install Directory:  ${INSTALL_DIR}"
echo -e "WAN Interface:      ${WAN_INTERFACE}"
echo -e "LAN Interface:      ${LAN_INTERFACE}"
echo -e "Gateway IP:         192.168.2.1"
echo -e "Web Interface:      http://192.168.2.1:8081"
echo -e "Admin Username:     admin"
echo -e "Admin Password:     admin123"
echo ""
echo -e "${CYAN}Service Status:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
docker ps --filter "name=homeguard" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
echo ""
systemctl status homeguard-failover.service --no-pager | head -5
echo ""
echo -e "${CYAN}Network Configuration:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
ip addr show "${LAN_INTERFACE}" | grep -E "inet "
echo ""
echo -e "${CYAN}Next Steps:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "1. Connect TP-Link Deco M5 to ${LAN_INTERFACE} on Raspberry Pi"
echo "2. Configure Deco M5 in Access Point (AP) mode"
echo "3. Connect a device to Deco M5 Wi-Fi"
echo "4. Open browser - you should see HomeguardGuard splash screen"
echo "5. Internet will be blocked until you enter TOTP code"
echo "6. Access admin panel: http://192.168.2.1:8081"
echo ""
echo -e "${CYAN}Useful Commands:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "View logs:              docker-compose logs -f"
echo "Restart container:      docker-compose restart"
echo "Stop container:         docker-compose stop"
echo "Start container:        docker-compose start"
echo "Rebuild container:      docker-compose up -d --build"
echo "Monitor failover:       journalctl -u homeguard-failover -f"
echo "Check iptables:         iptables -L -n -v"
echo ""
echo -e "${YELLOW}Important Notes:${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "• SSH and VNC access will ALWAYS work, even if internet is blocked"
echo "• Failover monitor will automatically bypass Docker if internet fails"
echo "• Container auto-updates from git on every restart"
echo "• TOTP secrets are in: ${INSTALL_DIR}/totp_secrets.json"
echo "• Configuration: /etc/homeguard/config.yaml"
echo ""
echo -e "${GREEN}Setup completed successfully! 🎉${NC}"
echo ""
