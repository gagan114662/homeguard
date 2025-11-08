# HomeguardGuard - Dockerized Raspberry Pi Network Router

🚀 **Quick Start:** Run `sudo ./setup.sh` on your Raspberry Pi

## What This Does

Turns your Raspberry Pi into a network router that:
- ✅ Routes all traffic through HomeguardGuard Docker container
- ✅ Provides TOTP-based authentication for network access
- ✅ Automatically updates from git on container restart
- ✅ Auto-fails over to bypass Docker if internet fails
- ✅ Preserves SSH/VNC access at all times

## Architecture

```
Internet → eth0 → [Docker HomeguardGuard] → eth1 → TP-Link Deco M5 → Wi-Fi Clients
                   ↓
              Automatic Failover
              (if internet fails)
                   ↓
Internet → eth0 → Direct Routing → eth1 → TP-Link Deco M5 → Wi-Fi Clients
```

## Hardware Setup

1. **Raspberry Pi**: 2 Ethernet ports required
   - `eth0`: Connect to ISP router
   - `eth1`: Connect to TP-Link Deco M5

2. **TP-Link Deco M5**: Configure in **Access Point (AP) mode**
   - DHCP: Disabled (Pi handles DHCP)
   - Mode: Access Point only

## Installation

### One-Command Setup

```bash
git clone -b dockerized-homeguard https://github.com/GetFoolish/homeguard.git
cd homeguard
sudo ./setup.sh
```

This installs everything automatically!

### What Gets Installed

- ✅ Docker & Docker Compose
- ✅ Network routing configuration
- ✅ HomeguardGuard Docker container
- ✅ Failover monitoring service
- ✅ Auto-start on boot

## Usage

### Access Web Interface

```
http://192.168.2.1:8081
```

**Default Credentials:**
- Username: `admin`
- Password: `admin123`

### Check Status

```bash
# Docker container status
docker ps

# Failover monitor status
sudo systemctl status homeguard-failover

# View logs
docker-compose logs -f
sudo journalctl -u homeguard-failover -f
```

### Common Operations

```bash
# Restart container (triggers auto-update)
docker-compose restart

# Stop container
docker-compose stop

# Start container
docker-compose start

# Rebuild container
docker-compose up -d --build

# View real-time logs
docker-compose logs -f
```

## Features

### 🔄 Auto-Update
Container automatically pulls latest code from git on every restart:
```bash
docker-compose restart  # Triggers git pull
```

### 🛡️ Automatic Failover
Monitor checks internet every 10 seconds:
- **3 failures** → Bypass Docker (Route 2)
- **3 successes** → Restore Docker (Route 1)

### 🔐 Always-Available Access
These services work even when internet is blocked:
- **SSH**: Port 22
- **VNC**: Port 5900
- **Web UI**: Port 8081

### 🎯 TOTP Authentication
- Clients see captive portal splash screen
- Internet blocked until TOTP code entered
- Time-limited access (15min to forever)
- QR codes for easy setup

## Testing Success

1. **Connect Wi-Fi device to Deco M5**
2. **Open browser** → Should see HomeguardGuard splash screen
3. **Internet blocked** → No access until TOTP entered
4. **Enter TOTP code** → Internet access granted
5. **SSH to Pi** → Works even when internet blocked: `ssh pi@192.168.2.1`

## Configuration Files

| File | Location | Purpose |
|------|----------|---------|
| Main Config | `/etc/homeguard/config.yaml` | HomeguardGuard settings |
| Docker Compose | `/opt/homeguard/docker-compose.yml` | Container config |
| TOTP Secrets | `/opt/homeguard/totp_secrets.json` | Auth codes |

## Troubleshooting

### Internet Not Working

```bash
# Emergency restore (bypasses Docker)
sudo /opt/homeguard/scripts/emergency-restore-internet.sh
```

### Container Won't Start

```bash
# Check logs
docker-compose logs

# Rebuild from scratch
docker-compose down
docker-compose up -d --build
```

### Can't Access Web UI

```bash
# Check container is running
docker ps | grep homeguard

# Restart container
docker-compose restart
```

### Failover Not Working

```bash
# Check monitor service
sudo systemctl status homeguard-failover

# Restart monitor
sudo systemctl restart homeguard-failover

# View monitor logs
sudo journalctl -u homeguard-failover -f
```

## File Structure

```
homeguard/
├── setup.sh                        # 🚀 Main setup script (run this!)
├── Dockerfile                      # Docker container definition
├── docker-compose.yml              # Container orchestration
├── docker-entrypoint.sh            # Auto-update script
├── DOCKER_SETUP.md                 # 📚 Complete documentation
├── src/                            # Application code
├── scripts/
│   ├── setup-network-routing.sh   # Network configuration
│   ├── monitor-failover.sh        # Failover monitoring
│   └── emergency-restore-internet.sh
└── systemd/
    └── homeguard-failover.service # Systemd service
```

## Network Configuration

| Setting | Value |
|---------|-------|
| WAN Interface | eth0 |
| LAN Interface | eth1 |
| Gateway IP | 192.168.2.1 |
| Network | 192.168.2.0/24 |
| DHCP Range | 192.168.2.100-200 (handled by Deco M5) |
| Web Port | 8081 |
| Proxy Port | 8888 |

## Advanced Configuration

### Change Gateway IP

Edit `/etc/homeguard/config.yaml`:
```yaml
gateway_ip: 192.168.2.1  # Change this
```

Then restart:
```bash
docker-compose restart
sudo ./scripts/setup-network-routing.sh
```

### Disable Auto-Update

Edit `docker-compose.yml`:
```yaml
environment:
  - GIT_AUTO_UPDATE=false
```

### Change Failover Thresholds

Edit `scripts/monitor-failover.sh`:
```bash
CHECK_INTERVAL=10        # Seconds between checks
FAILURE_THRESHOLD=3      # Failures before failover
SUCCESS_THRESHOLD=3      # Successes before restore
```

Then restart:
```bash
sudo systemctl restart homeguard-failover
```

## Documentation

- **Complete Guide**: [DOCKER_SETUP.md](./DOCKER_SETUP.md)
- **Original Docs**: See main repository files

## Support

- **Issues**: https://github.com/GetFoolish/homeguard/issues
- **Logs**: `/var/log/homeguard/`
- **Status**: `docker ps` and `sudo systemctl status homeguard-failover`

---

**Branch**: `dockerized-homeguard`
**Version**: 1.0.0
**Last Updated**: 2025-11-08
