# HomeguardGuard Quick Reference Card

## Common Operations

### Container Management
```bash
# View status
docker ps

# View logs (live)
docker-compose logs -f

# Restart (triggers auto-update)
docker-compose restart

# Stop
docker-compose stop

# Start
docker-compose start

# Rebuild
docker-compose up -d --build

# Remove and recreate
docker-compose down
docker-compose up -d
```

### Failover Monitor
```bash
# Status
sudo systemctl status homeguard-failover

# Restart
sudo systemctl restart homeguard-failover

# Stop
sudo systemctl stop homeguard-failover

# Start
sudo systemctl start homeguard-failover

# View logs (live)
sudo journalctl -u homeguard-failover -f

# View last 50 lines
sudo journalctl -u homeguard-failover -n 50

# Check current mode
cat /var/run/homeguard-failover-state
```

### Network Diagnostics
```bash
# Check interfaces
ip addr show

# Check routing
ip route show

# Check NAT rules
sudo iptables -t nat -L -n -v

# Check firewall rules
sudo iptables -L -n -v

# Check IP forwarding
cat /proc/sys/net/ipv4/ip_forward

# Test internet
ping -c 3 8.8.8.8

# Test DNS
nslookup google.com
```

### Configuration
```bash
# Edit main config
sudo nano /etc/homeguard/config.yaml

# Edit Docker config
nano /opt/homeguard/docker-compose.yml

# After config changes
docker-compose restart
```

### Logs
```bash
# Container logs
docker-compose logs -f

# Failover logs
sudo journalctl -u homeguard-failover -f

# System logs
sudo journalctl -xe

# Specific log file
tail -f /var/log/homeguard/failover.log
```

### Emergency Procedures
```bash
# Emergency restore internet
sudo /opt/homeguard/scripts/emergency-restore-internet.sh

# Manual failover to Route 2
sudo systemctl stop homeguard-failover
docker-compose stop
# Internet should still work via direct routing

# Force Route 1
sudo systemctl restart homeguard-failover
docker-compose start
```

## Key Files & Locations

| Item | Location |
|------|----------|
| Application | `/opt/homeguard/` |
| Configuration | `/etc/homeguard/config.yaml` |
| TOTP Secrets | `/opt/homeguard/totp_secrets.json` |
| Database | Docker volume: `homeguard-data` |
| Logs | `/var/log/homeguard/` |
| State File | `/var/run/homeguard-failover-state` |
| Systemd Service | `/etc/systemd/system/homeguard-failover.service` |

## Network Configuration

| Parameter | Value |
|-----------|-------|
| WAN Interface | eth0 |
| LAN Interface | eth1 |
| Gateway IP | 192.168.2.1 |
| Network | 192.168.2.0/24 |
| Web Port | 8081 |
| Proxy Port | 8888 |
| SSH Port | 22 (always accessible) |
| VNC Port | 5900 (always accessible) |

## Access Points

| Service | URL/Address |
|---------|-------------|
| Web UI | http://192.168.2.1:8081 |
| SSH | `ssh pi@192.168.2.1` |
| Admin User | admin |
| Admin Pass | admin123 (change this!) |

## Monitoring

### Check Everything is Running
```bash
# One command to check all
echo "=== Docker ===" && docker ps && \
echo "" && echo "=== Failover ===" && systemctl status homeguard-failover --no-pager && \
echo "" && echo "=== Network ===" && ip addr show eth1 | grep inet
```

### Watch Logs in Real-Time
```bash
# Terminal 1: Container logs
docker-compose logs -f

# Terminal 2: Failover logs
sudo journalctl -u homeguard-failover -f
```

### Health Check
```bash
# Container health
docker ps --format "table {{.Names}}\t{{.Status}}"

# Failover state
cat /var/run/homeguard-failover-state

# Network connectivity
ping -c 1 8.8.8.8 && echo "Internet: UP" || echo "Internet: DOWN"
```

## Troubleshooting Quick Fixes

### Container Won't Start
```bash
docker-compose down
docker-compose up -d --build
docker-compose logs --tail=50
```

### No Internet
```bash
# Check current mode
cat /var/run/homeguard-failover-state

# Force failover
sudo systemctl restart homeguard-failover

# Emergency bypass
sudo /opt/homeguard/scripts/emergency-restore-internet.sh
```

### Can't Access Web UI
```bash
# Check container
docker ps | grep homeguard

# Check port
netstat -tlnp | grep 8081

# Restart
docker-compose restart
```

### Failover Not Working
```bash
sudo systemctl restart homeguard-failover
sudo journalctl -u homeguard-failover -n 50
```

### SSH Not Working
```bash
# Add explicit rule
sudo iptables -I INPUT -p tcp --dport 22 -j ACCEPT

# Restart SSH
sudo systemctl restart ssh
```

## Useful One-Liners

```bash
# Show all HomeguardGuard processes
ps aux | grep -E 'homeguard|docker|python'

# Show network connections
netstat -tlnp | grep -E '8081|8888|22|5900'

# Show iptables in compact form
sudo iptables -S

# Show Docker disk usage
docker system df

# Clean Docker cache
docker system prune -a

# Count connected clients
sudo iptables -L HOMEGUARD_ACCEPT -n -v 2>/dev/null || echo "Container not running"

# Show git status
cd /opt/homeguard && git status

# Trigger update
docker-compose restart && docker-compose logs -f
```

## Daily Maintenance

### Morning Check
```bash
cd /opt/homeguard
docker ps
sudo systemctl status homeguard-failover
docker-compose logs --tail=20
```

### Weekly Maintenance
```bash
# Update system
sudo apt-get update && sudo apt-get upgrade -y

# Restart services (triggers git pull)
docker-compose restart

# Check logs for errors
docker-compose logs --tail=100 | grep -i error
sudo journalctl -u homeguard-failover --since "1 week ago" | grep -i error
```

### Monthly Backup
```bash
# Backup configuration
sudo tar -czf ~/homeguard-backup-$(date +%Y%m%d).tar.gz \
    /etc/homeguard/ \
    /opt/homeguard/totp_secrets.json \
    /opt/homeguard/docker-compose.yml

# Backup database
docker exec homeguard cp /app/data/homeguard.db /tmp/
docker cp homeguard:/tmp/homeguard.db ~/homeguard-db-$(date +%Y%m%d).db
```

## Performance Monitoring

```bash
# CPU and memory
docker stats homeguard --no-stream

# Disk usage
df -h
docker system df

# Network traffic
sudo iftop -i eth0

# Active connections
netstat -an | grep ESTABLISHED | wc -l
```

## Update Procedures

### Update Application from Git
```bash
# Auto-update (just restart)
docker-compose restart

# Manual update
cd /opt/homeguard
git pull origin dockerized-homeguard
docker-compose up -d --build
```

### Update System Packages
```bash
sudo apt-get update
sudo apt-get upgrade -y
sudo reboot  # If kernel updated
```

## Security Checks

```bash
# Check firewall rules
sudo iptables -L -n -v

# Check SSH configuration
sudo sshd -T | grep -E 'permitrootlogin|passwordauth'

# Check open ports
sudo netstat -tlnp

# Check failed login attempts
sudo journalctl -u ssh --since "1 day ago" | grep -i failed

# Update admin password
sudo nano /etc/homeguard/config.yaml
# Then restart: docker-compose restart
```

## Modes of Operation

### Transparent Mode (No Blocking)
```bash
# Edit config
sudo nano /etc/homeguard/config.yaml
# Set: gateway_mode: transparent

# Restart
docker-compose restart
```

### Testing Mode (Block Specific IP)
```bash
sudo nano /etc/homeguard/config.yaml
# Set: gateway_mode: totp_testing
# Set: testing_ip: 192.168.2.52

docker-compose restart
```

### Full TOTP Mode (Block All)
```bash
sudo nano /etc/homeguard/config.yaml
# Set: gateway_mode: totp_full

docker-compose restart
```

## Status Dashboard (One Command)

```bash
clear && echo "╔══════════════════════════════════════════╗" && \
echo "║   HomeguardGuard Status Dashboard        ║" && \
echo "╚══════════════════════════════════════════╝" && \
echo "" && \
echo "Docker Container:" && docker ps --format "  {{.Names}}: {{.Status}}" | grep homeguard && \
echo "" && \
echo "Failover Monitor:" && systemctl is-active homeguard-failover && \
echo "  Mode: $(cat /var/run/homeguard-failover-state 2>/dev/null || echo 'unknown')" && \
echo "" && \
echo "Network:" && \
echo "  Gateway IP: $(ip addr show eth1 | grep 'inet ' | awk '{print $2}' | cut -d/ -f1)" && \
echo "  Internet: $(ping -c 1 -W 1 8.8.8.8 >/dev/null 2>&1 && echo 'UP' || echo 'DOWN')" && \
echo "" && \
echo "Resources:" && \
docker stats homeguard --no-stream --format "  CPU: {{.CPUPerc}}  Memory: {{.MemPerc}}" 2>/dev/null || echo "  Container not running"
```

---

**Keep this file handy for daily operations!**

Print it out or bookmark it for quick access to common commands.
