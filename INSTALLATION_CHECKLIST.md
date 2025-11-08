# HomeguardGuard Installation Checklist

Use this checklist to verify successful installation and operation.

## Pre-Installation Checklist

### Hardware
- [ ] Raspberry Pi (3B+, 4, or 5) with power supply
- [ ] 2 Ethernet cables
- [ ] TP-Link Deco M5 mesh Wi-Fi system
- [ ] SD card (16GB+) with Raspberry Pi OS installed
- [ ] Monitor/keyboard for initial setup (or SSH access)

### Network Connections
- [ ] ISP router connected to Pi's **eth0** port
- [ ] TP-Link Deco M5 connected to Pi's **eth1** port
- [ ] Pi has internet access via eth0
- [ ] Pi is accessible via SSH (optional but recommended)

### Pre-requisites Verified
```bash
# Check Raspberry Pi model
cat /proc/device-tree/model

# Check network interfaces exist
ip link show eth0
ip link show eth1

# Check internet connectivity
ping -c 3 8.8.8.8
```

## Installation Steps

### Step 1: Clone Repository
```bash
git clone -b dockerized-homeguard https://github.com/GetFoolish/homeguard.git
cd homeguard
```

**Verification:**
- [ ] Repository cloned successfully
- [ ] On `dockerized-homeguard` branch: `git branch`
- [ ] Can see `setup.sh` file: `ls -la setup.sh`

### Step 2: Run Setup Script
```bash
sudo ./setup.sh
```

**Expected Output:**
- [ ] System packages updated
- [ ] Docker installed and running
- [ ] Repository cloned to `/opt/homeguard`
- [ ] Network routing configured
- [ ] Docker container built
- [ ] Container started successfully
- [ ] Failover service installed and started
- [ ] No errors in setup output

**Verification Commands:**
```bash
# Check Docker is running
docker ps | grep homeguard

# Check failover service
sudo systemctl status homeguard-failover

# Check network interfaces
ip addr show eth1 | grep 192.168.2.1
```

### Step 3: Verify Container Health
```bash
# Check container status
docker ps

# Expected output: STATUS should show "Up" and "(healthy)"
# Container: homeguard
# Ports: 0.0.0.0:8081->8081/tcp, 0.0.0.0:8888->8888/tcp
```

**Verification:**
- [ ] Container status: `Up` (not `Restarting` or `Exited`)
- [ ] Health status: `healthy` (wait up to 40 seconds after start)
- [ ] Ports exposed: 8081, 8888

**Check Logs:**
```bash
docker-compose logs --tail=50
```

Expected log entries:
- [ ] "HomeguardGuard Network Gateway starting..."
- [ ] "Configuration loaded from: /etc/homeguard/config.yaml"
- [ ] "Phase Management System: Starting..."
- [ ] No error messages

### Step 4: Verify Network Routing
```bash
# Check IP forwarding enabled
cat /proc/sys/net/ipv4/ip_forward
# Should output: 1

# Check iptables NAT rules
sudo iptables -t nat -L -n | grep MASQUERADE
# Should show rule for eth0

# Check FORWARD rules
sudo iptables -L FORWARD -n
# Should show rules for eth0/eth1
```

**Verification:**
- [ ] IP forwarding enabled
- [ ] NAT/MASQUERADE configured
- [ ] FORWARD rules configured
- [ ] Captive portal redirect configured (port 80 → 8081)

### Step 5: Verify Failover Monitor
```bash
# Check service status
sudo systemctl status homeguard-failover

# Check logs
sudo journalctl -u homeguard-failover -n 20
```

**Verification:**
- [ ] Service status: `active (running)`
- [ ] No errors in logs
- [ ] See "HomeguardGuard Failover Monitor Started" message
- [ ] State file exists: `cat /var/run/homeguard-failover-state`
- [ ] Current mode: `route1`

## Post-Installation Testing

### Test 1: Web UI Access
```bash
# From Pi itself
curl http://localhost:8081

# From another device on network
# Browser: http://192.168.2.1:8081
```

**Verification:**
- [ ] Web UI accessible from Pi
- [ ] Web UI accessible from network device
- [ ] Splash screen loads correctly
- [ ] Can see TOTP code entry form

### Test 2: TP-Link Deco Configuration
**Configure Deco M5:**
- [ ] Deco connected to Pi's eth1 port
- [ ] Deco configured in **Access Point (AP) mode** (not Router mode)
- [ ] Deco DHCP **disabled** (Pi will handle DHCP)
- [ ] Deco Wi-Fi enabled with SSID configured

**Verification:**
- [ ] Can see Deco Wi-Fi network from phone/laptop
- [ ] Can connect to Deco Wi-Fi network
- [ ] Device receives IP in range 192.168.2.x

### Test 3: Client Device Connection
**Connect Wi-Fi device to Deco:**
- [ ] Device connects to Wi-Fi successfully
- [ ] Device receives IP: 192.168.2.x
- [ ] Gateway set to: 192.168.2.1

**Verify TOTP blocking:**
- [ ] Open browser on Wi-Fi device
- [ ] Redirected to HomeguardGuard splash screen
- [ ] Internet access blocked (can't access google.com)
- [ ] Can access 192.168.2.1:8081 (web UI)

**Verify TOTP authentication:**
- [ ] Get TOTP code from QR code scanner app
- [ ] Enter code in splash screen
- [ ] Code accepted (valid for 30 seconds)
- [ ] Internet access granted
- [ ] Can access google.com

### Test 4: SSH Access (Critical)
```bash
# From another device on network
ssh pi@192.168.2.1
```

**Verification (test in ALL scenarios):**
- [ ] SSH works when internet is allowed
- [ ] SSH works when internet is blocked
- [ ] SSH works when Docker container is stopped
- [ ] SSH works when in failover mode (Route 2)

**If SSH doesn't work, this is CRITICAL - troubleshoot immediately!**

### Test 5: Automatic Failover
**Simulate Docker failure:**
```bash
# Stop Docker container
docker-compose stop

# Wait 30-40 seconds (3 checks × 10s interval)
```

**Verification:**
- [ ] Wait ~30 seconds after stopping container
- [ ] Check state: `cat /var/run/homeguard-failover-state`
- [ ] Should show: `CURRENT_MODE=route2`
- [ ] Internet still works (bypassing Docker)
- [ ] Check logs: `sudo journalctl -u homeguard-failover -n 30`
- [ ] Should see "Activating Route 2: Bypass Docker"

**Test recovery:**
```bash
# Start Docker container
docker-compose start

# Wait 30-40 seconds
```

**Verification:**
- [ ] Wait ~30 seconds after starting container
- [ ] Check state: `cat /var/run/homeguard-failover-state`
- [ ] Should show: `CURRENT_MODE=route1`
- [ ] Back to normal operation
- [ ] Should see "Activating Route 1: Traffic through Docker"

### Test 6: Auto-Update
```bash
# Restart container to trigger update
docker-compose restart

# Watch logs during restart
docker-compose logs -f
```

**Verification:**
- [ ] Logs show "[Auto-Update] Checking for updates from git..."
- [ ] Logs show "Already at latest version" or "Successfully updated"
- [ ] Container restarts successfully
- [ ] Application still working after restart

### Test 7: Persistence After Reboot
```bash
# Reboot the Pi
sudo reboot

# Wait for Pi to restart, then verify:
```

**After reboot, verify:**
- [ ] Docker service auto-started: `systemctl status docker`
- [ ] HomeguardGuard container running: `docker ps`
- [ ] Failover monitor running: `systemctl status homeguard-failover`
- [ ] Network routing still configured: `ip addr show eth1`
- [ ] Web UI accessible: http://192.168.2.1:8081
- [ ] Client devices can connect and authenticate

## Success Criteria

All of the following must be true:

### Essential Requirements
- [x] ✅ Docker container running and healthy
- [x] ✅ Web UI accessible at http://192.168.2.1:8081
- [x] ✅ Wi-Fi clients can connect to Deco M5
- [x] ✅ Clients see HomeguardGuard splash screen
- [x] ✅ Internet blocked until TOTP entered
- [x] ✅ TOTP authentication works
- [x] ✅ Internet access granted after TOTP

### Management Access (CRITICAL)
- [x] ✅ SSH works in ALL scenarios (internet blocked, Docker down, failover active)
- [x] ✅ Web UI accessible even when internet blocked
- [x] ✅ Can monitor logs: `docker-compose logs -f`

### Failover System
- [x] ✅ Failover monitor running
- [x] ✅ Auto-switches to Route 2 when Docker fails
- [x] ✅ Auto-restores to Route 1 when Docker recovers
- [x] ✅ Internet works in both routes

### Automation
- [x] ✅ Container auto-updates from git on restart
- [x] ✅ Services auto-start on boot
- [x] ✅ Configuration persists across reboots

## Troubleshooting Common Issues

### Issue: Container won't start
**Symptoms:** `docker ps` shows container exited or restarting

**Debug:**
```bash
docker-compose logs --tail=100
docker inspect homeguard
```

**Common causes:**
- Missing dependencies in requirements.txt
- Configuration file errors
- Port conflicts (8081, 8888 already in use)

**Fix:**
```bash
docker-compose down
docker-compose up -d --build
```

### Issue: No internet on clients
**Symptoms:** Clients connected but can't access internet

**Debug:**
```bash
# Check IP forwarding
cat /proc/sys/net/ipv4/ip_forward  # Should be 1

# Check NAT rules
sudo iptables -t nat -L -n | grep MASQUERADE

# Check if failover bypassed Docker
cat /var/run/homeguard-failover-state
```

**Fix:**
```bash
# Re-run network setup
sudo ./scripts/setup-network-routing.sh

# Or emergency restore
sudo ./scripts/emergency-restore-internet.sh
```

### Issue: SSH not working
**Symptoms:** Cannot SSH to Pi (THIS IS CRITICAL!)

**Debug:**
```bash
# Check SSH service
sudo systemctl status ssh

# Check firewall rules
sudo iptables -L INPUT -n | grep 22

# Check network interface
ip addr show eth1
```

**Fix:**
```bash
# Ensure SSH always allowed
sudo iptables -I INPUT -p tcp --dport 22 -j ACCEPT

# Restart SSH
sudo systemctl restart ssh
```

### Issue: Failover not working
**Symptoms:** Internet dies when Docker stops

**Debug:**
```bash
# Check failover service
sudo systemctl status homeguard-failover

# Check logs
sudo journalctl -u homeguard-failover -n 50

# Check if script is executable
ls -la /opt/homeguard/scripts/monitor-failover.sh
```

**Fix:**
```bash
# Restart failover service
sudo systemctl restart homeguard-failover

# Or reinstall
sudo cp /opt/homeguard/systemd/homeguard-failover.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl restart homeguard-failover
```

### Issue: TOTP codes not working
**Symptoms:** Valid TOTP codes rejected

**Debug:**
```bash
# Check TOTP secrets file
cat /opt/homeguard/totp_secrets.json

# Check container can access it
docker exec homeguard cat /app/totp_secrets.json

# Check system time (TOTP requires accurate time)
date
```

**Fix:**
```bash
# Sync system time
sudo apt-get install -y ntp
sudo systemctl restart ntp

# Restart container
docker-compose restart
```

## Final Verification Checklist

Before considering the installation complete:

- [ ] All installation steps completed without errors
- [ ] All post-installation tests passed
- [ ] Can access web UI from client device
- [ ] TOTP authentication working
- [ ] SSH access working in all scenarios
- [ ] Failover tested and working
- [ ] Auto-update verified
- [ ] Reboot tested and services auto-start
- [ ] Client devices can connect and use internet
- [ ] Documentation reviewed and understood

## Installation Complete! 🎉

If all checkboxes are marked, your HomeguardGuard Dockerized Router is ready for production use!

**Quick Reference:**
- Web UI: http://192.168.2.1:8081
- Admin: admin / admin123
- Logs: `docker-compose logs -f`
- Monitor: `sudo journalctl -u homeguard-failover -f`
- Emergency: `sudo ./scripts/emergency-restore-internet.sh`

**Next Steps:**
- Change default admin password in `/etc/homeguard/config.yaml`
- Set up TOTP codes for your users
- Configure Deco M5 SSID and Wi-Fi password
- Test with multiple client devices
- Monitor logs for 24-48 hours to ensure stability
