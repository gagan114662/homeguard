#!/bin/bash
# Failover monitoring script for HomeguardGuard
# Monitors internet connectivity and automatically switches between:
# - Route 1 (Normal): eth0 -> Docker -> eth1
# - Route 2 (Failover): eth0 -> eth1 (bypass Docker)

set -e

# Configuration
WAN_INTERFACE="eth0"
LAN_INTERFACE="eth1"
GATEWAY_IP="192.168.2.1"
CHECK_INTERVAL=10  # seconds between checks
FAILURE_THRESHOLD=3  # consecutive failures before failover
SUCCESS_THRESHOLD=3  # consecutive successes before restoring

# Test targets (multiple for redundancy)
TEST_TARGETS=("8.8.8.8" "1.1.1.1" "208.67.222.222")
PING_TIMEOUT=5
PING_COUNT=1

# State file
STATE_FILE="/var/run/homeguard-failover-state"
LOG_FILE="/var/log/homeguard/failover.log"

# Color output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging function
log() {
    local level=$1
    shift
    local message="$@"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${timestamp} [${level}] ${message}" | tee -a "${LOG_FILE}"
}

# Check if running as root
if [ "$EUID" -ne 0 ]; then
    log "ERROR" "${RED}This script must be run as root${NC}"
    exit 1
fi

# Create log directory
mkdir -p /var/log/homeguard

# Initialize state
CURRENT_MODE="unknown"
CONSECUTIVE_FAILURES=0
CONSECUTIVE_SUCCESSES=0

# Load previous state if exists
if [ -f "${STATE_FILE}" ]; then
    source "${STATE_FILE}"
    log "INFO" "${BLUE}Loaded previous state: ${CURRENT_MODE}${NC}"
else
    CURRENT_MODE="route1"
    echo "CURRENT_MODE=route1" > "${STATE_FILE}"
    log "INFO" "${BLUE}Initialized state: ${CURRENT_MODE}${NC}"
fi

# Function to check internet connectivity
check_internet() {
    local success=0

    for target in "${TEST_TARGETS[@]}"; do
        if ping -c ${PING_COUNT} -W ${PING_TIMEOUT} -I "${WAN_INTERFACE}" "${target}" >/dev/null 2>&1; then
            success=1
            break
        fi
    done

    return $((1 - success))
}

# Function to check if Docker is running
check_docker() {
    if docker ps --filter "name=homeguard" --filter "status=running" | grep -q homeguard; then
        return 0
    else
        return 1
    fi
}

# Function to activate Route 1 (Normal: traffic through Docker)
activate_route1() {
    log "INFO" "${GREEN}Activating Route 1: Traffic through Docker${NC}"

    # Flush FORWARD chain
    iptables -F FORWARD

    # Set default policy
    iptables -P FORWARD DROP

    # Allow established connections
    iptables -A FORWARD -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT

    # Allow forwarding from LAN to WAN (Docker will filter)
    iptables -A FORWARD -i "${LAN_INTERFACE}" -o "${WAN_INTERFACE}" -j ACCEPT

    # Allow management access
    iptables -A FORWARD -p tcp --dport 22 -j ACCEPT   # SSH
    iptables -A FORWARD -p tcp --dport 5900 -j ACCEPT # VNC
    iptables -A FORWARD -p tcp --dport 8081 -j ACCEPT # Web UI

    # Ensure NAT is active
    iptables -t nat -C POSTROUTING -o "${WAN_INTERFACE}" -j MASQUERADE 2>/dev/null || \
        iptables -t nat -A POSTROUTING -o "${WAN_INTERFACE}" -j MASQUERADE

    # Ensure captive portal redirect
    iptables -t nat -C PREROUTING -i "${LAN_INTERFACE}" -p tcp --dport 80 -j REDIRECT --to-port 8081 2>/dev/null || \
        iptables -t nat -A PREROUTING -i "${LAN_INTERFACE}" -p tcp --dport 80 -j REDIRECT --to-port 8081

    # Start Docker if not running
    if ! check_docker; then
        log "INFO" "${YELLOW}Starting HomeguardGuard Docker container...${NC}"
        cd /opt/homeguard && docker-compose up -d
        sleep 5
    fi

    # Update state
    CURRENT_MODE="route1"
    echo "CURRENT_MODE=route1" > "${STATE_FILE}"

    log "INFO" "${GREEN}✓ Route 1 activated (Normal operation)${NC}"
}

# Function to activate Route 2 (Failover: bypass Docker)
activate_route2() {
    log "WARNING" "${RED}Activating Route 2: Bypass Docker (Failover)${NC}"

    # Flush FORWARD chain
    iptables -F FORWARD

    # Set default policy to ACCEPT (bypass all filtering)
    iptables -P FORWARD ACCEPT

    # Simple forwarding rules
    iptables -A FORWARD -i "${LAN_INTERFACE}" -o "${WAN_INTERFACE}" -j ACCEPT
    iptables -A FORWARD -i "${WAN_INTERFACE}" -o "${LAN_INTERFACE}" -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT

    # Ensure NAT is active
    iptables -t nat -C POSTROUTING -o "${WAN_INTERFACE}" -j MASQUERADE 2>/dev/null || \
        iptables -t nat -A POSTROUTING -o "${WAN_INTERFACE}" -j MASQUERADE

    # Remove captive portal redirect (bypass Docker)
    iptables -t nat -D PREROUTING -i "${LAN_INTERFACE}" -p tcp --dport 80 -j REDIRECT --to-port 8081 2>/dev/null || true

    # Update state
    CURRENT_MODE="route2"
    echo "CURRENT_MODE=route2" > "${STATE_FILE}"

    log "WARNING" "${RED}✓ Route 2 activated (Failover - Docker bypassed)${NC}"
}

# Function to ensure SSH/VNC always work
ensure_management_access() {
    # Always allow SSH and VNC to the Pi itself
    iptables -C INPUT -p tcp --dport 22 -j ACCEPT 2>/dev/null || \
        iptables -A INPUT -p tcp --dport 22 -j ACCEPT

    iptables -C INPUT -p tcp --dport 5900 -j ACCEPT 2>/dev/null || \
        iptables -A INPUT -p tcp --dport 5900 -j ACCEPT
}

# Main monitoring loop
log "INFO" "${GREEN}========================================${NC}"
log "INFO" "${GREEN}HomeguardGuard Failover Monitor Started${NC}"
log "INFO" "${GREEN}========================================${NC}"
log "INFO" "WAN Interface: ${WAN_INTERFACE}"
log "INFO" "LAN Interface: ${LAN_INTERFACE}"
log "INFO" "Check Interval: ${CHECK_INTERVAL}s"
log "INFO" "Failure Threshold: ${FAILURE_THRESHOLD}"
log "INFO" "Success Threshold: ${SUCCESS_THRESHOLD}"
log "INFO" "Current Mode: ${CURRENT_MODE}"
log "INFO" "${GREEN}========================================${NC}"

# Main loop
while true; do
    # Ensure management access is always available
    ensure_management_access

    # Check internet connectivity
    if check_internet; then
        # Internet is working
        CONSECUTIVE_FAILURES=0
        CONSECUTIVE_SUCCESSES=$((CONSECUTIVE_SUCCESSES + 1))

        if [ "${CURRENT_MODE}" = "route2" ] && [ ${CONSECUTIVE_SUCCESSES} -ge ${SUCCESS_THRESHOLD} ]; then
            log "INFO" "${GREEN}Internet stable for ${CONSECUTIVE_SUCCESSES} checks, restoring Route 1${NC}"
            activate_route1
            CONSECUTIVE_SUCCESSES=0
        elif [ "${CURRENT_MODE}" = "route1" ]; then
            # Check if Docker is still running
            if ! check_docker; then
                log "WARNING" "${YELLOW}Docker container not running, attempting to start...${NC}"
                cd /opt/homeguard && docker-compose up -d || log "ERROR" "${RED}Failed to start Docker${NC}"
            fi
        fi
    else
        # Internet is down
        CONSECUTIVE_SUCCESSES=0
        CONSECUTIVE_FAILURES=$((CONSECUTIVE_FAILURES + 1))

        log "WARNING" "${YELLOW}Internet check failed (${CONSECUTIVE_FAILURES}/${FAILURE_THRESHOLD})${NC}"

        if [ "${CURRENT_MODE}" = "route1" ] && [ ${CONSECUTIVE_FAILURES} -ge ${FAILURE_THRESHOLD} ]; then
            log "ERROR" "${RED}Internet down for ${CONSECUTIVE_FAILURES} checks, activating failover${NC}"
            activate_route2
            CONSECUTIVE_FAILURES=0
        fi
    fi

    # Status update
    if [ $(($(date +%s) % 60)) -eq 0 ]; then
        log "INFO" "${BLUE}Status: Mode=${CURRENT_MODE} | Docker=$(check_docker && echo 'UP' || echo 'DOWN') | Internet=$(check_internet && echo 'UP' || echo 'DOWN')${NC}"
    fi

    # Wait before next check
    sleep ${CHECK_INTERVAL}
done
