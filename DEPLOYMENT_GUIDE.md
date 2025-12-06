# Throwback Mac Deployment Guide

## Overview

This guide provides step-by-step instructions for deploying and testing the complete throwback_mac infrastructure. The deployment consists of three main services:

1. **Netatalk** - AFP file server with MySQL CNID backend
2. **jrouter** - AppleTalk router for EtherTalk connectivity
3. **macproxy_classic** - HTTP proxy for vintage web browsers

## Prerequisites

### System Requirements

- **macOS 10.13+** (for Docker and D-Bus support)
- **Docker Desktop 4.0+** (or Docker Engine with Docker Compose)
- **4GB+ RAM** available for Docker
- **10GB+ free disk space** for containers and volumes
- **Network interface** available for AppleTalk (typically `en0`)

### Required Software

```bash
# Install Homebrew if not already installed
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Install Docker Desktop (recommended for macOS)
brew install docker docker-compose

# Or install Colima (lightweight Docker alternative)
brew install colima
```

### Check System Setup

```bash
# Verify Docker is running
docker --version
docker-compose --version

# Check available network interfaces
ifconfig | grep "^[a-z]" | awk '{print $1}' | sed 's/:$//'

# Check D-Bus availability (required for Zeroconf)
ls -la /var/run/dbus/
```

## Step 1: Initial Setup

### 1.1 Clone Configuration Files

The repository already contains all necessary configuration files. Verify they exist:

```bash
cd /path/to/throwback_mac

# Verify configuration files
ls -la docker-compose.yml
ls -la .envrc.example
ls -la jrouter/jrouter.yaml
ls -la macproxy/config.py
```

### 1.2 Create Environment File

Copy the example environment file and customize for your setup:

```bash
# Copy template
cp .envrc.example .envrc

# Edit configuration (use your preferred editor)
nano .envrc
# OR
vim .envrc
```

### 1.3 Configure Environment Variables

Edit `.envrc` with your specific configuration:

```bash
# Critical: Change these passwords!
export AFP_USER="macuser"
export AFP_PASS="ChangeMe123!Secure"

export AFP_USER2="guest"
export AFP_PASS2="GuestPass123!Secure"

# Database passwords MUST match!
export MARIADB_ROOT_PASSWORD="DBPass123!Secure"
export AFP_CNID_SQL_PASS="DBPass123!Secure"

# Verify your network interface
# Run: ifconfig | grep "^[a-z]"
export ATALKD_INTERFACE="en0"
export JROUTER_INTERFACE="en0"

# Optional: Customize server names
export SERVER_NAME="My Throwback Mac"
export SHARE_NAME="Files"
export SHARE_NAME2="Time Machine"
```

### 1.4 Load Environment Variables

If using direnv:

```bash
# Install direnv if needed
brew install direnv

# Allow direnv to load .envrc
direnv allow

# Verify environment variables loaded
env | grep AFP
env | grep MARIADB
```

Or manually set environment variables:

```bash
# Source the .envrc file manually
source .envrc

# Or set directly for this shell session
export $(cat .envrc | xargs)
```

### 1.5 Create Volume Directories

Ensure volume directories exist with correct permissions:

```bash
# Create directories
mkdir -p volumes/netatalk/{share,backup}

# Set permissions (should be owned by your user)
chmod 755 volumes/netatalk/{share,backup}
ls -la volumes/netatalk/
```

## Step 2: Pre-Deployment Validation

### 2.1 Validate docker-compose.yml

```bash
# Check YAML syntax
docker-compose config > /dev/null

# Or with verbose output
docker-compose config
```

### 2.2 Verify Environment Variables

```bash
# List all variables that will be used
echo "AFP Configuration:"
echo "  AFP_USER: $AFP_USER"
echo "  AFP_PASS: [$(echo -n $AFP_PASS | wc -c) chars]"
echo "  AFP_GROUP: $AFP_GROUP"
echo "  SERVER_NAME: $SERVER_NAME"
echo ""
echo "Database Configuration:"
echo "  MARIADB_ROOT_PASSWORD: [$(echo -n $MARIADB_ROOT_PASSWORD | wc -c) chars]"
echo "  AFP_CNID_SQL_PASS: [$(echo -n $AFP_CNID_SQL_PASS | wc -c) chars]"
echo "  Match: $([ \"$MARIADB_ROOT_PASSWORD\" = \"$AFP_CNID_SQL_PASS\" ] && echo 'YES' || echo 'NO - CRITICAL ERROR')"
echo ""
echo "Network Configuration:"
echo "  ATALKD_INTERFACE: $ATALKD_INTERFACE"
echo "  JROUTER_INTERFACE: $JROUTER_INTERFACE"
```

### 2.3 Check Docker Resources

```bash
# Check Docker disk space
docker system df

# View available resources for Docker
docker info | grep -A 5 "Memory:"

# Ensure sufficient free space
df -h | grep /var/lib/docker
```

## Step 3: Deployment

### 3.1 Start Services

```bash
# Start services in background
docker-compose up -d

# View startup progress
docker-compose logs -f
```

### 3.2 Monitor Startup

```bash
# Check container status
docker-compose ps

# Expected output:
# NAME               STATUS         PORTS
# netatalk_afp       Up (healthy)   548/tcp, 631/tcp
# cnid_mariadb       Up (healthy)   
# afp_adminer        Up             0.0.0.0:8081->8080/tcp
# jrouter_appletalk  Up             
# macproxy_vintage   Up             0.0.0.0:5001->5001/tcp
```

### 3.3 Wait for Health Checks

MariaDB takes time to initialize. Monitor logs:

```bash
# Watch database startup
docker-compose logs cnid_db

# Expected messages:
# cnid_mariadb | [Note] /usr/sbin/mysqld: ready for connections.

# Watch Netatalk connection
docker-compose logs netatalk | head -50
```

## Step 4: Verification

### 4.1 Verify All Containers Are Running

```bash
# Check status
docker-compose ps

# All containers should show "Up" status
```

### 4.2 Test Netatalk/AFP

```bash
# Check AFP port is listening
netstat -an | grep 548

# View Netatalk logs
docker-compose logs netatalk | head -30

# Expected: No connection errors to cnid_db
```

### 4.3 Test Database Connection

```bash
# Access Adminer web interface
open http://localhost:8081

# Login credentials:
# System: MySQL
# Server: cnid_db
# Username: root
# Password: [value of MARIADB_ROOT_PASSWORD]

# Verify database tables were created
docker-compose exec cnid_db \
  mariadb -u root -p${MARIADB_ROOT_PASSWORD} \
  -e "USE ${AFP_CNID_SQL_DB:-afp_db}; SHOW TABLES;"
```

### 4.4 Test jrouter

```bash
# Check jrouter logs
docker-compose logs jrouter

# View container info
docker-compose exec jrouter ps aux

# Monitor network interface (from host)
ifconfig ${ATALKD_INTERFACE:-en0}
```

### 4.5 Test macproxy

```bash
# Test proxy connectivity
curl -x localhost:5001 http://example.com | head -20

# Check macproxy logs
docker-compose logs macproxy
```

## Step 5: Testing with Vintage Mac

### 5.1 Network Configuration (Vintage Mac)

1. **Connect to Same Network**
   - Ensure vintage Mac is on the same local network as host
   - Verify network connectivity: `ping [host-ip]`

2. **AppleTalk Configuration** (if using System 7 or earlier)
   - Open Control Panels → Network Setup
   - Select "AppleTalk" protocol
   - Verify AppleTalk is active
   - Zone should appear as configured in jrouter.yaml

3. **AppleTalk (modern macs)**
   - Open System Preferences → Network
   - AppleTalk should be active (if supported by macOS version)
   - Verify in Chooser

### 5.2 Mount AFP Share

1. **Using Chooser**
   - Open Chooser
   - Select AppleShare icon
   - Select zone (should show "Throwback Mac" or configured zone name)
   - Select server (should show "Throwback Mac" or SERVER_NAME value)
   - Enter username and password from .envrc (AFP_USER/AFP_PASS)
   - Select shares to mount

2. **Using CLI** (if supported)
   ```bash
   # On the vintage Mac:
   mount_afp afp://username:password@host.ip/ShareName /Volumes/ShareName
   ```

3. **Verify Mount**
   - Shares should appear on desktop
   - Files should be accessible
   - Try creating a test file

### 5.3 Time Machine Testing

1. **Configure Time Machine**
   - Open System Preferences → Time Machine
   - Select "Change Disk"
   - Select the mounted Time Machine backup share
   - Enable Time Machine

2. **Test Backup**
   - Time Machine should start backup
   - Monitor progress in Time Machine preferences
   - Check host disk usage: `docker exec cnid_mariadb du -sh /var/lib/mysql`

### 5.4 Test macproxy Web Access

1. **Configure Browser Proxy**
   - Open web browser network preferences
   - Set HTTP proxy: `[host-ip]:5001`
   - No authentication required

2. **Test Website Access**
   - Visit: `http://wikipedia.org` (if Wikipedia extension enabled)
   - Visit: `http://reddit.com` (if Reddit extension enabled)
   - Pages should be stripped of modern CSS/JS for compatibility

## Step 6: Monitoring and Maintenance

### 6.1 Regular Health Checks

```bash
# Daily health check script
#!/bin/bash
echo "=== Container Status ==="
docker-compose ps

echo -e "\n=== Database Health ==="
docker-compose exec cnid_db mariadb-admin -u root -p${MARIADB_ROOT_PASSWORD} ping

echo -e "\n=== Disk Usage ==="
docker system df

echo -e "\n=== Recent Errors ==="
docker-compose logs --tail=20 netatalk | grep -i error
```

### 6.2 Volume Management

```bash
# List volumes
docker volume ls | grep throwback

# Inspect database volume
docker volume inspect cnid_db_data

# Backup database volume
docker run --rm \
  -v cnid_db_data:/data \
  -v $(pwd)/backups:/backup \
  alpine tar czf /backup/cnid_db_$(date +%Y%m%d).tar.gz -C /data .

# Backup share directory
tar czf backups/share_$(date +%Y%m%d).tar.gz volumes/netatalk/share/
```

### 6.3 Log Management

```bash
# View all logs
docker-compose logs

# Follow logs for specific service
docker-compose logs -f netatalk

# Export logs to file
docker-compose logs > deployment_$(date +%Y%m%d).log

# Clean up old logs (Docker daemon default)
docker system prune --volumes --force
```

## Troubleshooting

### Container Won't Start

```bash
# Check detailed error logs
docker-compose logs [service-name]

# Verify environment variables
docker-compose config

# Check resource availability
docker system df

# Rebuild images if needed
docker-compose down
docker-compose up --build -d
```

### Database Connection Failed

```bash
# Check database is running
docker-compose logs cnid_db

# Verify passwords match
echo "MARIADB_ROOT_PASSWORD: $MARIADB_ROOT_PASSWORD"
echo "AFP_CNID_SQL_PASS: $AFP_CNID_SQL_PASS"
[ "$MARIADB_ROOT_PASSWORD" = "$AFP_CNID_SQL_PASS" ] && echo "MATCH" || echo "MISMATCH"

# Test database directly
docker-compose exec cnid_db mariadb -u root -p${MARIADB_ROOT_PASSWORD} -e "SHOW DATABASES;"
```

### AFP Not Appearing in Chooser

```bash
# Check Netatalk is running
docker-compose ps netatalk

# Check for Zeroconf/mDNS registration
docker-compose logs netatalk | grep -i "mdns\|zeroconf"

# Check D-Bus is accessible
ls -la /var/run/dbus/

# Verify network interface
ifconfig ${ATALKD_INTERFACE:-en0}
```

### Network Interface Issues

```bash
# List available interfaces
ifconfig | grep "^[a-z]" | awk '{print $1}' | sed 's/:$//'

# Test interface with jrouter
docker-compose exec jrouter ip addr show

# Check Docker container can access interface
docker exec jrouter_appletalk ip route
```

## Performance Tuning

### MariaDB Optimization

```yaml
# Add to cnid_db service in docker-compose.yml:
environment:
  - MARIADB_MAX_ALLOWED_PACKET=256M
  - MARIADB_INNODB_BUFFER_POOL_SIZE=512M
```

### Network Performance

- Use wired Ethernet (not WiFi) for better AppleTalk reliability
- Verify interface has low packet loss: `ping -c 10 255.255.255.255`
- Monitor jrouter metrics: `curl http://localhost:9459/metrics`

## Cleanup

### Stop Services

```bash
# Stop all containers
docker-compose stop

# Stop and remove containers
docker-compose down

# Remove volumes (CAREFUL - loses data!)
docker-compose down --volumes
```

### Remove Everything

```bash
# Stop and remove all containers and volumes
docker-compose down --volumes

# Remove Docker images
docker rmi netatalk:latest mariadb:latest adminer:latest \
          gitea.drjosh.dev/josh/jrouter:latest rdmark/macproxy:latest

# Clean up Docker system
docker system prune --volumes --force
```

## Security Considerations

### Password Management

- Never commit `.envrc` to version control (already in `.gitignore`)
- Use strong passwords (16+ characters, mixed case, numbers, symbols)
- Rotate passwords regularly in production

### Network Security

- Restrict AFP port 548 to trusted networks using firewall
- Consider using VPN for remote access
- Monitor jrouter peer connections in `jrouter/jrouter.yaml`

### Database Security

- MariaDB container is not exposed to host network
- Regular backups of `cnid_db_data` volume
- Monitor disk space usage: `docker exec cnid_mariadb du -sh /var/lib/mysql`

## Support and Resources

- **Netatalk Documentation**: https://netatalk.io/
- **Netatalk Docker Guide**: https://netatalk.io/docker
- **jrouter Repository**: https://gitea.drjosh.dev/josh/jrouter
- **macproxy_classic Repository**: https://github.com/rdmark/macproxy_classic
- **GlobalTalk Network**: https://globaltalk.network/

## Next Steps

1. ✅ Complete initial setup (Steps 1-2)
2. ✅ Deploy services (Step 3)
3. ✅ Verify deployment (Step 4)
4. Test with vintage Mac (Step 5)
5. Set up monitoring (Step 6)
6. Optimize performance for your use case

---

**Last Updated**: December 2024  
**Status**: Deployment Ready
