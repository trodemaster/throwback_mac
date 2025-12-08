# throwback_mac

Docker configs for supporting older mac hosts

## Overview

This project deploys a complete infrastructure for supporting vintage Macintosh computers with modern network services:

1. **Netatalk** - AFP (Apple Filing Protocol) server with MySQL CNID backend for file sharing
2. **jrouter** - AppleTalk router for EtherTalk network connectivity
3. **macproxy_classic** - HTTP proxy for vintage web browsers to access modern web content

## Deployment Architecture

All services are orchestrated using Docker Compose with a single `docker-compose.yml` file. The services communicate via a bridge network, while Netatalk and jrouter use host network mode for proper AppleTalk functionality.

### Services

| Service | Purpose | Network | Ports |
|---------|---------|---------|-------|
| netatalk | AFP file server | host | 548 (AFP), 631 (CUPS) |
| cnid_db | MariaDB for CNID backend | bridge | internal |
| adminer | Database admin UI | bridge | 8081 |
| jrouter | AppleTalk router | host | 9459 (monitoring) |
| macproxy | HTTP proxy for vintage browsers | bridge | 5001 |

## Quick Start

### 1. Prerequisites

- Docker and Docker Compose installed
- direnv installed (for `.envrc` management)
- macOS with D-Bus available (for Zeroconf/mDNS)
- Network interface available for AppleTalk (typically `en0`)

### 2. Configuration

Copy the example environment file and customize for your setup:

```bash
cp .envrc.example .envrc
# Edit .envrc with your desired configuration
direnv allow
```

Key configuration options in `.envrc`:

- `AFP_USER` / `AFP_PASS` - AFP user credentials (max 8 characters for password)
- `AFP_GROUP` - Unix group name for AFP user
- `SERVER_NAME` - Name of the AFP server (appears in Chooser)
- `SHARE_NAME` - Primary AFP share name
- `AFP_SHARE_PATH` - Path to share directory (e.g., `/mnt/zen-macos`)
- `ATALKD_INTERFACE` - Network interface for AppleTalk (default: en0)
- `JROUTER_INTERFACE` - Network interface for jrouter (default: en0)
- `AFP_CNID_SQL_HOST` - Database host (use 127.0.0.1 for TCP, not socket)
- `AFP_CNID_SQL_PORT` - Database port (default: 3306)
- `MARIADB_ROOT_PASSWORD` / `AFP_CNID_SQL_PASS` - Database passwords (must match)

### 3. Directory Structure

```
throwback_mac/
├── README.md                    # Project overview and usage
├── docker-compose.yml           # Main orchestration file
├── .envrc.example              # Environment variables template
├── .envrc                       # Your configuration (git-ignored)
├── Makefile                    # Make command interface for services
├── jrouter/
│   └── jrouter.yaml           # jrouter AppleTalk configuration
├── netatalk/
│   └── AppleVolumes.default   # Netatalk volume definitions
├── macproxy/
│   └── config.py              # macproxy extensions configuration
└── volumes/
    └── netatalk/
        └── share/             # AFP primary share (mounted from external path)
```

### 4. Launch Services with Make

This project uses `make` commands for simplified service management:

```bash
# Load environment variables
direnv allow

# Start all services
make

# Start just Netatalk + database
make netatalk

# Start Netatalk + jrouter
make jrouter

# View logs
make logs

# View logs for specific service
make netatalk-logs

# Stop all services
make down

# Stop and remove containers/volumes
make clean

# Full rebuild (clean + build + start)
make rebuild
```

See **Implementation.md** for complete Makefile command reference, deployment procedures, and troubleshooting guide.

### 5. Verify Deployment

```bash
# Check container status
make ps

# Check Netatalk logs
make netatalk-logs

# Access Adminer UI for database management
open http://localhost:8081

# Test macproxy
curl -x localhost:5001 http://example.com
```

## Configuration Details

### Netatalk AFP Server

The Netatalk container provides AFP file sharing with:

- MySQL CNID backend for metadata and performance
- Single configurable share via `AFP_SHARE_PATH` environment variable
- Zeroconf/mDNS support for automatic network discovery
- CUPS printing support for classic Mac OS applications
- Host network mode for proper AppleTalk functionality

**Environment Variables:**
- `AFP_USER`, `AFP_PASS` - User credentials (max 8 chars for password)
- `AFP_GROUP` - Unix group name
- `SERVER_NAME` - Displayed AFP server name
- `SHARE_NAME` - Share volume name
- `AFP_SHARE_PATH` - Local path to share (mounted as /mnt/afpshare in container)
- `ATALKD_INTERFACE` - Network interface for AppleTalk

**Volume Configuration:**
The `AppleVolumes.default` file defines available shares and uses the MySQL CNID backend for each.

### jrouter AppleTalk Router

The jrouter service provides AppleTalk network routing capabilities:

- Requires `NET_RAW` capability for EtherTalk packet handling
- Uses host network mode for direct network access
- Configuration via `jrouter/jrouter.yaml`
- Monitoring interface on port 9459

**Configuration File:** `jrouter/jrouter.yaml`
```yaml
local_ip: YOUR_IP_ADDRESS
monitoring_addr: ":9459"
ethertalk:
  - device: en0                    # Network interface
    zone_name: "Your Zone"         # AppleTalk zone name
    net_start: 1234               # Network range start
    net_end: 1234                 # Network range end
open_peering: true
peerlist_url: "http://example.com/peers.txt"
```

### macproxy_classic HTTP Proxy

The macproxy service enables vintage web browsers to access modern web content:

- Default port: 5001 (configurable via `MACPROXY_PORT`)
- Built-in extensions for popular sites (Reddit, Wikipedia, etc.)
- Extensions configuration via `macproxy/config.py`
- Strips incompatible HTML/CSS for vintage browser compatibility

**Supported Extensions:**
- Hackaday (text-only articles)
- YouTube (MacFlim video support)
- NPR news
- Reddit (with comments and images)
- WayBack Machine
- Weather (US only)
- Wiby (personal websites)
- Wikipedia

## Network Requirements

### Host Network Mode and Bridge Network Coordination

**Important Network Architecture:**
- **Netatalk** and **jrouter** use `network_mode: host` for AppleTalk/EtherTalk functionality
- **cnid_db** (MariaDB) is on the bridge network but exposes port 3306 to the host
- **Netatalk** (running on host network) connects to MariaDB via `localhost:3306` (not the bridge network DNS)
- This ensures AppleTalk routing works while maintaining database connectivity

### Host Network Access

- Netatalk and jrouter require host network mode for AppleTalk
- D-Bus access needed for Zeroconf/mDNS (`/var/run/dbus:/var/run/dbus`)
- `NET_ADMIN` capability for Netatalk
- `NET_RAW` capability for jrouter

### Port Assignments

- **548** (TCP) - AFP file sharing
- **631** (TCP) - CUPS printing
- **3306** (TCP) - MariaDB database (exposed for host network access)
- **8081** (TCP) - Adminer database UI (internal network)
- **9459** (TCP) - jrouter monitoring (internal network)
- **5001** (TCP) - macproxy HTTP proxy

### Firewall Considerations

Ensure your firewall rules allow:
- Inbound on port 548 for AFP clients
- Inbound on port 631 for CUPS printing (if needed)
- Network broadcast/multicast for AppleTalk/mDNS
- EtherTalk packets on your configured interface

## Troubleshooting

### Services Won't Start

1. Check direnv is properly loaded: `direnv status`
2. Verify environment variables: `env | grep AFP`
3. Check Docker daemon is running
4. Review logs: `docker-compose logs [SERVICE_NAME]`

### Testing Network Port Connectivity

#### Testing TCP Ports

```bash
# Test if TCP port is listening (requires nc/netcat)
nc -zv localhost 548         # AFP port
nc -zv localhost 631         # CUPS port
nc -zv localhost 3306        # MariaDB port
nc -zv localhost 8081        # Adminer port
nc -zv localhost 5001        # macproxy port
nc -zv localhost 9459        # jrouter monitoring port

# Using lsof to see what processes are listening on ports (requires sudo)
sudo lsof -i TCP:548         # AFP server
sudo lsof -i TCP:631         # CUPS
sudo lsof -i TCP:3306        # Database
```

#### Testing UDP Ports

```bash
# Test if UDP port is accessible (requires nc/netcat with -u flag)
nc -uz localhost 201         # AppleTalk DDP (requires GRPC forwarder)
nc -uz localhost 66          # Zone Information Protocol (optional)

# Using ss command to check UDP listening ports in Lima VM
lima ss -ulnp               # Show all UDP listening ports in VM
lima ss -ulnp | grep 201    # Check if port 201 is listening
lima ss -ulnp | grep atalkd # Check atalkd process

# From macOS host, check UDP forwarding (requires sudo)
sudo ss -ulnp | grep -E "201|66"
```

#### Checking Services from Lima VM

```bash
# Enter Lima shell
lima

# Check all listening TCP ports
ss -tlnp

# Check all listening UDP ports  
ss -ulnp

# Check specific port
ss -tlnp | grep 548         # AFP
ss -ulnp | grep 201         # AppleTalk DDP

# Check process status
ps aux | grep atalkd        # AppleTalk daemon
ps aux | grep afpd          # AFP daemon
ps aux | grep netatalk      # All Netatalk processes

# Exit Lima shell
exit
```

#### From Docker Container

```bash
# Check if netatalk services are running in container
docker exec netatalk_afp ps aux | grep -E "atalkd|afpd|papd"

# Check ports in container (requires docker exec with ss/netstat)
docker exec netatalk_afp ss -tlnp | grep 548
docker exec netatalk_afp ss -ulnp | grep 201
```

### Enabling UDP Port Forwarding for AppleTalk

UDP port forwarding requires Lima to use the gRPC forwarder instead of SSH. To enable:

```bash
# Option 1: Start Lima with GRPC forwarder (one-time)
LIMA_SSH_PORT_FORWARDER=false limactl start default

# Option 2: Persistent - Add to shell profile (~/.zshrc or ~/.bashrc)
export LIMA_SSH_PORT_FORWARDER=false
# Then restart Lima
limactl stop default
limactl start default
```

**Verify UDP forwarding is working:**

```bash
# Check Lima hostagent logs show UDP port forwarding (look for lines like):
# INFO[0013] [hostagent] Forwarding UDP from 0.0.0.0:201 to 0.0.0.0:201
limactl shell default cat /var/log/hostagent.log | grep UDP
```

### AFP Connection Issues

1. Verify server appears in Chooser: Check Netatalk logs for mDNS registration
2. Check network interface: `ATALKD_INTERFACE` must match your active interface
3. Firewall rules: Ensure port 548 (TCP) and 201 (UDP) are accessible
4. D-Bus availability: Required for Zeroconf on macOS
5. Verify AppleTalk is enabled: Check `afp.conf` has `appletalk = yes`

### Database Connection Errors

1. Verify passwords match: `AFP_CNID_SQL_PASS` == `MARIADB_ROOT_PASSWORD`
2. Wait for database to be healthy: Check `docker-compose ps`
3. Access Adminer at `http://localhost:8081` to verify database connectivity

### jrouter Issues

1. Check network interface: `JROUTER_INTERFACE` must be correct
2. Verify jrouter.yaml is valid YAML
3. Check monitoring: `curl http://localhost:9459` (from inside container network)
4. Review logs: `docker-compose logs jrouter`
5. Verify UDP ports 201 and 66 are forwarded from Lima VM

### macproxy Issues

1. Test proxy: `curl -x localhost:5001 http://example.com`
2. Check port mapping: Verify `MACPROXY_PORT` setting
3. Review config.py for extension configuration
4. Check logs: `docker-compose logs macproxy`

## Development and Testing

### Manual Testing Checklist

- [ ] All containers start without errors
- [ ] Netatalk connects to MariaDB successfully
- [ ] AFP shares appear in Chooser on vintage Mac
- [ ] Can mount AFP shares and access files
- [ ] Time Machine can backup to secondary share
- [ ] AppleTalk zone visible in Chooser
- [ ] macproxy accessible on port 5001
- [ ] Vintage browser can browse through proxy

### Database Administration

Access the Adminer web interface at `http://localhost:8081`:
- Server: `cnid_db`
- User: `root`
- Password: value of `MARIADB_ROOT_PASSWORD`

### Logs

View logs for all services or individual services using make:

```bash
# All services
make logs

# Specific service
make netatalk-logs
make cnid-db-logs
make jrouter-logs
make macproxy-logs
```

## Security Considerations

### Passwords

- All passwords stored in `.envrc` (git-ignored)
- Ensure `.envrc` is not committed to version control
- Use strong passwords in production
- Never share `.envrc` files

### Network Security

- AFP shares accessible only to authenticated users
- Consider firewall rules for port restrictions
- jrouter configuration should be reviewed for peer security
- macproxy may require authentication in production

### Database

- MariaDB container not exposed to host network
- Database accessible only from internal network
- Regular backups recommended for production use

## Persistence and Volumes

### Persistent Volumes

- `cnid_db_data` - MariaDB database files (managed by Docker)
- `AFP_SHARE_PATH` - AFP share data (local filesystem, mounted to container)

### Volume Management

```bash
# List volumes
docker volume ls | grep throwback

# Inspect volume
docker volume inspect cnid_db_data

# Backup volume
docker run --rm -v cnid_db_data:/data -v $(pwd):/backup \
  alpine tar czf /backup/cnid_db_backup.tar.gz -C /data .

# Restore volume
docker run --rm -v cnid_db_data:/data -v $(pwd):/backup \
  alpine tar xzf /backup/cnid_db_backup.tar.gz -C /data
```

## Performance Tuning

### MariaDB Configuration

For better performance with many files:

```yaml
environment:
  - MARIADB_ROOT_PASSWORD=${MARIADB_ROOT_PASSWORD}
  - MARIADB_DATABASE=${AFP_CNID_SQL_DB:-afp_db}
  - MARIADB_INITDB_SKIP_TZINFO=yes
```

### Network Interface Selection

- Use dedicated network interface if possible
- Avoid interfaces with high traffic
- Test with `ifstat` to monitor interface performance

## Related Links

- [Netatalk Documentation](https://netatalk.io/)
- [Netatalk Docker Guide](https://netatalk.io/docker)
- [jrouter Repository](https://gitea.drjosh.dev/josh/jrouter)
- [macproxy_classic Repository](https://github.com/rdmark/macproxy_classic)
- [GlobalTalk Network](https://globaltalk.network/)

## Status

**Current Phase**: Debugging Netatalk startup issues

### Completed
- [x] docker-compose.yml configuration with all three services
- [x] .envrc.example environment variables template
- [x] Makefile with service management commands
- [x] jrouter/jrouter.yaml template configuration
- [x] macproxy/config.py extensions configuration
- [x] AppleVolumes.default custom volume configuration
- [x] Time Machine configuration removed
- [x] Docker Compose v2 migration
- [x] Command output visibility in Makefile

### In Progress / TODO
- [ ] **URGENT**: Fix Netatalk container startup loop (see Implementation.md for details)
- [ ] Test Netatalk container startup and database connectivity
- [ ] Test AFP share accessibility from vintage Mac
- [ ] Test jrouter AppleTalk networking
- [ ] Test macproxy HTTP proxy functionality
- [ ] Verify all containers health checks
- [ ] Document troubleshooting solutions from testing

### Known Issues
- Netatalk container fails during entrypoint "Setting up users and groups" phase
- See **Implementation.md** for detailed debugging information

## License

See LICENSE file for details.
