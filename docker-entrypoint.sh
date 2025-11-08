#!/bin/bash
# Docker entrypoint script for HomeguardGuard
# Performs git pull on container restart to ensure latest code

set -e

echo "========================================"
echo "HomeguardGuard Docker Container Starting"
echo "========================================"

# Auto-update from git if enabled
if [ "${GIT_AUTO_UPDATE}" = "true" ]; then
    echo "[Auto-Update] Checking for updates from git..."

    cd /app

    # Configure git to allow operation in this directory
    git config --global --add safe.directory /app

    # Get current branch
    CURRENT_BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
    echo "[Auto-Update] Current branch: ${CURRENT_BRANCH}"

    # Determine target branch
    TARGET_BRANCH="${GIT_BRANCH:-main}"
    echo "[Auto-Update] Target branch: ${TARGET_BRANCH}"

    # Fetch latest changes
    if git fetch origin "${TARGET_BRANCH}" 2>/dev/null; then
        echo "[Auto-Update] Fetched latest changes from origin/${TARGET_BRANCH}"

        # Get commit hashes
        LOCAL_COMMIT=$(git rev-parse HEAD)
        REMOTE_COMMIT=$(git rev-parse "origin/${TARGET_BRANCH}")

        echo "[Auto-Update] Local commit:  ${LOCAL_COMMIT:0:8}"
        echo "[Auto-Update] Remote commit: ${REMOTE_COMMIT:0:8}"

        # Pull if there are updates
        if [ "${LOCAL_COMMIT}" != "${REMOTE_COMMIT}" ]; then
            echo "[Auto-Update] Updates available! Pulling changes..."

            # Stash any local changes
            git stash push -m "Auto-stash before update" 2>/dev/null || true

            # Pull changes
            if git pull origin "${TARGET_BRANCH}"; then
                echo "[Auto-Update] ✓ Successfully updated to latest version"

                # Reinstall dependencies if requirements.txt changed
                if git diff --name-only HEAD@{1} HEAD | grep -q "requirements.txt"; then
                    echo "[Auto-Update] requirements.txt changed, reinstalling dependencies..."
                    pip install --no-cache-dir -r /app/requirements.txt
                fi
            else
                echo "[Auto-Update] ✗ Failed to pull updates, continuing with current version"
            fi
        else
            echo "[Auto-Update] ✓ Already at latest version"
        fi
    else
        echo "[Auto-Update] ⚠ Could not fetch from remote, continuing with current version"
    fi
else
    echo "[Auto-Update] Disabled (GIT_AUTO_UPDATE=${GIT_AUTO_UPDATE})"
fi

# Create necessary directories
echo "[Setup] Creating directories..."
mkdir -p /etc/homeguard
mkdir -p /app/data
mkdir -p /var/log/homeguard

# Initialize config if it doesn't exist
if [ ! -f /etc/homeguard/config.yaml ]; then
    echo "[Setup] Creating default configuration..."
    cat > /etc/homeguard/config.yaml <<EOF
# HomeguardGuard Configuration
gateway_interface: eth1
client_interface: eth1
gateway_ip: 192.168.2.1
web_host: 0.0.0.0
web_port: 8081
gateway_mode: totp_full
admin_username: admin
admin_password: admin123
auto_recovery: true
log_level: INFO
database_url: sqlite+aiosqlite:///app/data/homeguard.db
EOF
    echo "[Setup] ✓ Default configuration created"
else
    echo "[Setup] ✓ Configuration already exists"
fi

# Display network interface information
echo "[Network] Available interfaces:"
ip addr show | grep -E "^[0-9]+:|inet " | head -20

# Display iptables capabilities
echo "[Network] Testing iptables access..."
if iptables -L -n >/dev/null 2>&1; then
    echo "[Network] ✓ iptables access confirmed"
else
    echo "[Network] ✗ WARNING: iptables access denied - container may need --privileged"
fi

# Display configuration
echo "[Config] Active configuration:"
echo "  - Gateway Interface: ${GATEWAY_INTERFACE:-eth1}"
echo "  - Gateway IP: ${GATEWAY_IP:-192.168.2.1}"
echo "  - Web Port: ${WEB_PORT:-8081}"
echo "  - Log Level: ${LOG_LEVEL:-INFO}"

echo "========================================"
echo "Starting HomeguardGuard Application..."
echo "========================================"

# Execute the main command
exec "$@"
