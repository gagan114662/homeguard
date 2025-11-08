# Dockerfile for HomeguardGuard Network Gateway
# This container runs as a network router with iptables access

FROM python:3.11-slim

# Install system dependencies
RUN apt-get update && apt-get install -y \
    iptables \
    iproute2 \
    iputils-ping \
    net-tools \
    git \
    procps \
    && rm -rf /var/lib/apt/lists/*

# Create application directory
WORKDIR /app

# Copy requirements first for better caching
COPY requirements.txt .

# Install Python dependencies
RUN pip install --no-cache-dir -r requirements.txt

# Copy application code
COPY src/ ./src/
COPY scripts/ ./scripts/
COPY totp_secrets.json .

# Create config directory
RUN mkdir -p /etc/homeguard

# Copy entrypoint script
COPY docker-entrypoint.sh /docker-entrypoint.sh
RUN chmod +x /docker-entrypoint.sh

# Expose ports
# 8081: Web admin interface & captive portal
# 8888: HTTP proxy server
EXPOSE 8081 8888

# Set Python path
ENV PYTHONPATH=/app/src

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=40s --retries=3 \
    CMD curl -f http://localhost:8081/ || exit 1

# Run as root (required for iptables access)
USER root

# Entry point with auto-update
ENTRYPOINT ["/docker-entrypoint.sh"]

# Default command
CMD ["python", "-u", "src/main.py"]
