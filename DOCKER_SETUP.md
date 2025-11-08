# HomeguardGuard Docker Setup for Raspberry Pi

Complete guide for setting up HomeguardGuard as a Dockerized network router on Raspberry Pi with automatic failover.

## 🎯 Overview

This setup configures a Raspberry Pi to act as a network router that directs all traffic through the HomeguardGuard Docker application, with automatic failover to bypass the application if it disrupts internet connectivity.

### Architecture

```
ISP Router (eth0)
      ↓
Raspberry Pi (HomeguardGuard Router)
      ↓
  Docker Container (Traffic Filtering)
      ↓
TP-Link Deco M5 (eth1) - Access Point Mode
      ↓
  Client Devices (Wi-Fi)
```

### Traffic Flow

**Route 1 (Normal Operation):**
```
ISP → eth0 → Docker (homeguard) → eth1 → Deco M5 → Clients
```

**Route 2 (Failover - Docker bypassed):**
```
ISP → eth0 → iptables → eth1 → Deco M5 → Clients
```

## 📋 Prerequisites

### Hardware Requirements
- Raspberry Pi (3B+, 4, or 5 recommended)
- 2 Ethernet ports:
  - `eth0`: Connected to ISP router
  - `eth1`: Connected to TP-Link Deco M5
- TP-Link Deco M5 mesh Wi-Fi system
- SD card (16GB+ recommended)
- Stable power supply

### Software Requirements
- Raspberry Pi OS (Debian-based)
- Git
- Docker & Docker Compose (installed by setup script)
- Internet connection during setup

### Network Configuration
- ISP Router: Provides internet via DHCP on eth0
- Raspberry Pi: Acts as gateway (192.168.2.1/24)
- Deco M5: Configured in Access Point mode
- DHCP Range: 192.168.2.100 - 192.168.2.200

## 🚀 Quick Start (One Command)

On your Raspberry Pi, run:

```bash
# Clone the repository
git clone -b dockerized-homeguard https://github.com/GetFoolish/homeguard.git
cd homeguard

# Run setup script
sudo ./setup.sh
```

The setup script will:
1. ✅ Verify system requirements
2. ✅ Install dependencies (Docker, iptables, etc.)
3. ✅ Configure network interfaces
4. ✅ Setup IP forwarding and routing
5. ✅ Build Docker container
6. ✅ Start HomeguardGuard service
7. ✅ Install and start failover monitor
8. ✅ Configure systemd services for auto-start

## 📁 Project Structure

```
homeguard/
├── Dockerfile                      # Container definition
├── docker-compose.yml              # Container orchestration
├── docker-entrypoint.sh            # Auto-update on restart
├── setup.sh                        # Main installation script
├── src/                            # Application source code
├── scripts/
│   ├── setup-network-routing.sh   # Network configuration
│   ├── monitor-failover.sh        # Failover monitoring
│   └── set-mode.sh                # Operation mode switching
├── systemd/
│   └── homeguard-failover.service # Failover systemd service
└── totp_secrets.json              # TOTP authentication secrets
```

## 🔧 Manual Setup (Step by Step)

### Step 1: Install Dependencies

```bash
sudo apt-get update
sudo apt-get install -y \
    git \
    docker.io \
    docker-compose \
    iptables \
    iptables-persistent \
    curl \
    net-tools
```

### Step 2: Clone Repository

```bash
git clone -b dockerized-homeguard https://github.com/GetFoolish/homeguard.git /opt/homeguard
cd /opt/homeguard
```

### Step 3: Configure Network Routing

```bash
sudo ./scripts/setup-network-routing.sh
```

This script:
- Enables IP forwarding
- Configures static IP on eth1 (192.168.2.1)
- Sets up iptables NAT and forwarding rules
- Redirects HTTP traffic to captive portal

### Step 4: Build and Start Docker Container

```bash
sudo docker-compose build
sudo docker-compose up -d
```

### Step 5: Install Failover Monitor

```bash
sudo cp systemd/homeguard-failover.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable homeguard-failover.service
sudo systemctl start homeguard-failover.service
```

### Step 6: Verify Installation

```bash
# Check Docker container
docker ps

# Check failover service
sudo systemctl status homeguard-failover

# Check logs
docker-compose logs -f
sudo journalctl -u homeguard-failover -f
```

## 🔄 Auto-Update Mechanism

The Docker container automatically updates from the git repository on every restart.

### How It Works

1. Container starts
2. `docker-entrypoint.sh` runs
3. Performs `git pull origin main`
4. If updates found:
   - Pulls latest code
   - Reinstalls dependencies if `requirements.txt` changed
   - Starts application with new code

### Trigger Manual Update

```bash
# Restart container to trigger update
docker-compose restart

# Or rebuild completely
docker-compose up -d --build
```

### Disable Auto-Update

Edit `docker-compose.yml`:
```yaml
environment:
  - GIT_AUTO_UPDATE=false  # Change to false
```

## 🛡️ Failover System

### Overview

The failover monitor continuously checks internet connectivity and automatically switches between two routing modes:

| Mode | Description | When Active |
|------|-------------|-------------|
| **Route 1** | Traffic through Docker | Internet working normally |
| **Route 2** | Bypass Docker | Docker disrupting connectivity |

### Monitoring Parameters

| Parameter | Default | Description |
|-----------|---------|-------------|
| Check Interval | 10 seconds | Time between connectivity checks |
| Failure Threshold | 3 | Consecutive failures before failover |
| Success Threshold | 3 | Consecutive successes before restore |
| Test Targets | 8.8.8.8, 1.1.1.1, 208.67.222.222 | IPs to ping for connectivity check |

### Failover Behavior

**Triggering Failover (Route 1 → Route 2):**
1. Internet check fails 3 consecutive times
2. Monitor activates Route 2 (bypass Docker)
3. Removes captive portal redirect
4. Sets iptables to ACCEPT all traffic
5. Internet restored immediately

**Restoring Normal Operation (Route 2 → Route 1):**
1. Internet check succeeds 3 consecutive times
2. Monitor activates Route 1 (through Docker)
3. Starts Docker container if stopped
4. Restores HomeguardGuard filtering
5. Re-enables captive portal

### Monitor Logs

```bash
# Follow failover monitor logs
sudo journalctl -u homeguard-failover -f

# View last 100 lines
sudo journalctl -u homeguard-failover -n 100

# Check failover state
cat /var/run/homeguard-failover-state
```

## 🔐 Security & Management Access

### Always-Available Services

Even when internet is blocked or Docker is down, these services remain accessible:

| Service | Port | Protocol | Purpose |
|---------|------|----------|---------|
| SSH | 22 | TCP | Remote terminal access |
| VNC | 5900 | TCP | Virtual screen access |
| Web UI | 8081 | TCP | HomeguardGuard admin panel |

These are preserved via dedicated iptables rules that are never removed.

### SSH Access

```bash
# From another machine on the network
ssh pi@192.168.2.1

# Or from the internet (if port forwarded)
ssh pi@<your-public-ip>
```

### VNC Access

1. Install VNC server on Pi:
```bash
sudo apt-get install tightvncserver
vncserver :1
```

2. Connect from VNC client to `192.168.2.1:5900`

## 📊 Monitoring & Troubleshooting

### Check Container Status

```bash
# View running containers
docker ps

# View all containers (including stopped)
docker ps -a

# Check container logs
docker-compose logs -f

# Check last 50 lines
docker-compose logs --tail=50
```

### Check Network Configuration

```bash
# View interface configuration
ip addr show

# View routing table
ip route show

# View iptables rules
sudo iptables -L -n -v

# View NAT rules
sudo iptables -t nat -L -n -v
```

### Check Failover Status

```bash
# Failover service status
sudo systemctl status homeguard-failover

# Failover logs
sudo journalctl -u homeguard-failover -f

# Current routing mode
cat /var/run/homeguard-failover-state
```

### Common Issues

#### Issue: Container won't start
```bash
# Check Docker service
sudo systemctl status docker

# Check container logs
docker-compose logs

# Rebuild container
docker-compose down
docker-compose up -d --build
```

#### Issue: No internet connectivity
```bash
# Check WAN interface
ping -I eth0 8.8.8.8

# Manually trigger failover
sudo systemctl restart homeguard-failover

# Emergency restore
sudo ./scripts/emergency-restore-internet.sh
```

#### Issue: Can't access web UI
```bash
# Check if container is running
docker ps | grep homeguard

# Check port binding
netstat -tlnp | grep 8081

# Check firewall
sudo iptables -L INPUT -n | grep 8081
```

#### Issue: TOTP not working
```bash
# Verify TOTP secrets file
cat /opt/homeguard/totp_secrets.json

# Check container can read file
docker exec homeguard ls -la /app/totp_secrets.json

# View container logs for auth errors
docker-compose logs | grep -i totp
```

## 🎛️ Configuration

### Docker Container Configuration

Edit `/opt/homeguard/docker-compose.yml`:

```yaml
environment:
  - GIT_AUTO_UPDATE=true        # Enable/disable auto-update
  - GIT_BRANCH=main             # Git branch to pull from
  - LOG_LEVEL=INFO              # Logging level
```

### HomeguardGuard Configuration

Edit `/etc/homeguard/config.yaml`:

```yaml
# Network Configuration
gateway_interface: eth1
client_interface: eth1
gateway_ip: 192.168.2.1

# Web Interface
web_host: 0.0.0.0
web_port: 8081

# Operation Mode
gateway_mode: totp_full  # transparent, totp_testing, or totp_full

# Admin Credentials
admin_username: admin
admin_password: admin123

# Database
database_url: sqlite+aiosqlite:///app/data/homeguard.db
```

After changing configuration:
```bash
docker-compose restart
```

### Failover Monitor Configuration

Edit `/opt/homeguard/scripts/monitor-failover.sh`:

```bash
CHECK_INTERVAL=10        # Seconds between checks
FAILURE_THRESHOLD=3      # Failures before failover
SUCCESS_THRESHOLD=3      # Successes before restore
```

After changing configuration:
```bash
sudo systemctl restart homeguard-failover
```

## 🔧 Maintenance

### Update to Latest Version

```bash
# Container auto-updates on restart
docker-compose restart

# Or manually pull and rebuild
cd /opt/homeguard
git pull origin dockerized-homeguard
docker-compose up -d --build
```

### Backup Configuration

```bash
# Backup important files
sudo tar -czf homeguard-backup.tar.gz \
    /etc/homeguard/ \
    /opt/homeguard/totp_secrets.json \
    /opt/homeguard/docker-compose.yml

# Backup database
docker exec homeguard cp /app/data/homeguard.db /tmp/
docker cp homeguard:/tmp/homeguard.db ./homeguard-backup.db
```

### Restore Configuration

```bash
# Restore from backup
sudo tar -xzf homeguard-backup.tar.gz -C /

# Restart services
docker-compose restart
sudo systemctl restart homeguard-failover
```

### View Logs

```bash
# Container logs
docker-compose logs -f

# Failover monitor logs
sudo journalctl -u homeguard-failover -f

# System logs
sudo journalctl -xe
```

### Reset to Default

```bash
# Stop all services
docker-compose down
sudo systemctl stop homeguard-failover

# Remove volumes (WARNING: deletes database)
docker-compose down -v

# Restart from scratch
docker-compose up -d
sudo systemctl start homeguard-failover
```

## 🧪 Testing

### Test Normal Operation (Route 1)

```bash
# Ensure container is running
docker ps | grep homeguard

# Connect device to Wi-Fi
# Open browser - should see HomeguardGuard splash screen
# Internet should be blocked until TOTP entered

# Check iptables shows HOMEGUARD chains
sudo iptables -L | grep HOMEGUARD
```

### Test Failover (Route 1 → Route 2)

```bash
# Simulate Docker failure
docker-compose stop

# Wait 30 seconds (3 checks × 10s interval)
# Failover should activate

# Check state
cat /var/run/homeguard-failover-state
# Should show: CURRENT_MODE=route2

# Check logs
sudo journalctl -u homeguard-failover -n 20
```

### Test Recovery (Route 2 → Route 1)

```bash
# Start Docker
docker-compose start

# Wait 30 seconds (3 checks × 10s interval)
# Should restore to Route 1

# Check state
cat /var/run/homeguard-failover-state
# Should show: CURRENT_MODE=route1
```

### Test SSH Access (Always Available)

```bash
# From another device, SSH to Pi
ssh pi@192.168.2.1

# Should work even if:
# - Internet is blocked
# - Docker is stopped
# - Failover is active
```

## 📚 Additional Resources

### Useful Commands

```bash
# Docker Commands
docker-compose up -d          # Start in background
docker-compose down           # Stop and remove
docker-compose restart        # Restart services
docker-compose logs -f        # Follow logs
docker-compose ps             # List services
docker-compose exec homeguard bash  # Shell into container

# System Commands
sudo systemctl status homeguard-failover
sudo systemctl restart homeguard-failover
sudo systemctl enable homeguard-failover
sudo systemctl disable homeguard-failover

# Network Commands
ip addr show                  # Show interfaces
ip route show                 # Show routes
sudo iptables -L -n -v        # Show firewall rules
sudo iptables -t nat -L -n    # Show NAT rules
netstat -tlnp                 # Show listening ports
```

### File Locations

| File/Directory | Location | Purpose |
|----------------|----------|---------|
| Application Code | `/opt/homeguard/src/` | Python source |
| Configuration | `/etc/homeguard/config.yaml` | Main config |
| Database | `/opt/homeguard/data/homeguard.db` | SQLite DB |
| TOTP Secrets | `/opt/homeguard/totp_secrets.json` | Auth secrets |
| Docker Volumes | `/var/lib/docker/volumes/` | Persistent data |
| Logs | `/var/log/homeguard/` | Application logs |
| State File | `/var/run/homeguard-failover-state` | Failover state |

## 🆘 Emergency Procedures

### Complete Internet Outage

```bash
# Emergency restore script
sudo /opt/homeguard/scripts/emergency-restore-internet.sh

# This will:
# - Stop HomeguardGuard
# - Reset iptables to transparent mode
# - Restore basic internet connectivity
```

### Factory Reset

```bash
# Stop all services
docker-compose down
sudo systemctl stop homeguard-failover

# Remove everything
sudo rm -rf /opt/homeguard
sudo rm -rf /etc/homeguard
sudo rm /etc/systemd/system/homeguard-failover.service

# Reset iptables
sudo iptables -F
sudo iptables -t nat -F
sudo iptables -P FORWARD ACCEPT

# Reboot
sudo reboot
```

### Can't SSH to Pi

1. Connect monitor and keyboard directly to Pi
2. Login locally
3. Check network interfaces: `ip addr show`
4. Check SSH service: `sudo systemctl status ssh`
5. Reset networking if needed:
```bash
sudo systemctl restart networking
sudo systemctl restart ssh
```

## 📞 Support

- **GitHub Issues:** https://github.com/GetFoolish/homeguard/issues
- **Documentation:** This file
- **Logs Location:** `/var/log/homeguard/`

## 📝 License

See main repository for license information.

---

**Version:** 1.0.0
**Last Updated:** 2025-11-08
**Branch:** dockerized-homeguard
