# Lima VM Networking Configuration for throwback_mac

This document describes the Lima VM network and port forwarding configuration required for the throwback_mac Docker services.

## Overview

The throwback_mac services run in Docker within a Lima VM. Proper port forwarding configuration is essential to:
1. Access services from the Mac host
2. Support vintage Mac clients connecting to AFP/AppleTalk services
3. Maintain security by restricting internal services to localhost

## Lima Configuration

### VM Settings (lima.yaml)

**Network Type**: vzNAT
- Provides direct IP access from host to guest
- Better performance (~59 Gbits/sec)
- Port forwarding rules control localhost access

**Mounts**: 
- ~/Developer - writable (for throwback_mac source)
- ~/Downloads - writable
- ~/scratch - writable

## Port Forwarding Configuration

### throwback_mac Service Ports

| Service | Guest Port | Host Binding | Accessibility | Purpose |
|---------|------------|--------------|----------------|---------|
| **AFP** (Netatalk) | 548 | `0.0.0.0` | External | File sharing from vintage Macs |
| **CUPS** (Printing) | 631 | `0.0.0.0` | External | Printing from vintage Macs |
| **MariaDB** | 3306 | `127.0.0.1` | Localhost only | Database (security) |
| **Adminer** | 8081 | `127.0.0.1` | Localhost only | Database web UI |
| **macproxy** | 5001 | `127.0.0.1` | Localhost only | HTTP proxy for vintage browsers |
| **jrouter** | 9459 | `127.0.0.1` | Localhost only | AppleTalk router monitoring |
| **SSH** (Lima) | 22 → 6666 | `127.0.0.1` | Localhost only | SSH to Linux VM |
| **Docker Socket** | /var/run/docker.sock | Unix socket | Lima VM only | Docker access |

## Access Patterns

### From Mac Host

**Access vintage Mac services:**
```bash
# Connect to AFP from Mac (if on same network)
open "afp://throwback-mac.local/"

# Or via IP if direct access needed
open "afp://[LIMA-GUEST-IP]/"
```

**Access admin/debug tools locally:**
```bash
# Adminer database UI
open http://localhost:8081

# macproxy HTTP proxy (set in browser)
http://localhost:5001

# jrouter monitoring
curl http://localhost:9459/metrics
```

**SSH to Lima VM:**
```bash
ssh -p 6666 blake@localhost
```

### From Vintage Mac

**Connect to AFP server:**
- Chooser → AppleShare
- Server name: Throwback Mac (if Zeroconf working)
- Or use IP address of Lima guest directly

**Connect to AppleTalk:**
- Must be on same local network
- jrouter makes zone visible
- Services appear in Chooser

## Direct IP Access

With vzNAT, you can access guest services directly by IP address, bypassing port forwarding rules:

```bash
# Get Lima guest IP
limactl shell default ip addr show lima0

# Access services directly
curl http://[GUEST-IP]:8081        # Adminer (direct IP access)
curl http://[GUEST-IP]:5001        # macproxy
```

**Key Point**: Port forwarding rules only affect localhost access. Direct IP access bypasses them entirely.

## Security Considerations

### External vs. Internal Ports

**External Ports** (`hostIP: 0.0.0.0`):
- AFP (548) - Needed for vintage Mac clients
- CUPS (631) - Needed for vintage Mac printing
- Accessible from other machines on network

**Internal Ports** (`hostIP: 127.0.0.1`):
- MariaDB (3306) - Database only accessible locally
- Adminer (8081) - Admin UI for development
- macproxy (5001) - HTTP proxy for local testing
- jrouter (9459) - Router monitoring for development
- Only accessible from Mac host

### Firewall Rules

Consider adding firewall rules on the Mac:

```bash
# Allow AFP from trusted network only
sudo /usr/libexec/ApplicationFirewall/socketfilterfw --setglobalstate on

# Or use pf (packet filter) for more control
# See /etc/pf.conf
```

### Network Discovery

AFP services appear in Chooser via Zeroconf/mDNS if:
1. D-Bus is properly forwarded in Lima VM
2. netatalk container has D-Bus access
3. Mac and Linux VM are on same network

## Testing Connectivity

### 1. Check Lima VM Status

```bash
limactl list
limactl shell default docker ps
```

### 2. Check Port Forwarding

```bash
# From Mac, test AFP port
nc -zv localhost 548

# Test database port
nc -zv localhost 3306

# Test admin interfaces
curl -I http://localhost:8081
curl -I http://localhost:5001
```

### 3. Check Service Logs

```bash
# From Mac, SSH to Lima and check services
ssh -p 6666 blake@localhost
docker ps
docker logs netatalk
```

### 4. Test from Vintage Mac

```bash
# Ping Lima guest IP
ping [GUEST-IP]

# Try AFP connection
open "afp://[GUEST-IP]/"

# Check zone visibility
# Look in Chooser → AppleShare
```

## Troubleshooting

### AFP Not Visible in Chooser

1. Check netatalk container is running:
   ```bash
   docker ps | grep netatalk
   ```

2. Check D-Bus access:
   ```bash
   docker exec netatalk_afp dbus-send --print-reply /org/freedesktop/DBusObjectPath /org/freedesktop/DBus GetConnectionUnixProcessID
   ```

3. Check network interface:
   ```bash
   docker exec netatalk_afp ifconfig
   ```

### Can't Connect to Database from Host

1. Verify port forwarding is active:
   ```bash
   lsof -i :3306
   ```

2. Check database is accepting connections:
   ```bash
   docker logs cnid_mariadb
   ```

3. Verify credentials in .envrc match database

### Cannot SSH to Lima VM

1. Check SSH port forwarding:
   ```bash
   nc -zv localhost 6666
   ```

2. Verify SSH keys are loaded:
   ```bash
   ssh-add -L | grep -i lima
   ```

3. Try explicit port:
   ```bash
   ssh -p 6666 -i ~/.ssh/id_rsa blake@localhost
   ```

## Performance Considerations

### vzNAT Performance

- Throughput: ~59 Gbits/sec
- Suitable for all throwback_mac use cases
- Better than socket_vmnet (~3.5 Gbits/sec)

### Network Interface Selection

Current configuration uses `vzNAT: true` which:
- Provides IP address directly
- Simulates hardware network interface
- Best compatibility with Docker services

## Updating Port Forwarding

To modify port forwarding:

1. Edit `~/.lima/default/lima.yaml`
2. Update `portForwards` section
3. Stop VM: `limactl stop default`
4. Start VM: `limactl start default`
5. Services will use new forwarding rules

**Reference**: See PORTFORWARDS.md in macsl project for detailed configuration options

## Related Documentation

- **PORTFORWARDS.md** - Comprehensive Lima port forwarding guide
- **README.md** - throwback_mac project overview
- **DEPLOYMENT_GUIDE.md** - Service deployment walkthrough
- **docker-compose.yml** - Service definitions and port mappings

## Quick Commands

```bash
# Check Lima VM status
limactl list

# Get guest IP
limactl shell default ip addr show lima0

# SSH to Lima VM
ssh -p 6666 blake@localhost

# View Lima logs
limactl shell default journalctl -u docker

# Test port from Mac
nc -zv localhost 548

# Monitor throwback_mac services
docker compose ps
docker compose logs -f
```
