# Docker Architecture & Network Patterns

## Docker Compose Version Requirements

### ⚠️ CRITICAL: Docker Compose v2 Only

**This project ALWAYS uses Docker Compose v2** (modern, built-in tool). Never use the deprecated `docker-compose` command.

#### Why v2 Only?

- **Modern tool**: Integrated into Docker CLI as `docker compose`
- **Actively maintained**: Receives security updates and features
- **Better performance**: Improved startup and lifecycle management
- **Consistent behavior**: Reliable cross-platform support

#### Correct Usage (v2)

```bash
# ✅ CORRECT - Use this
docker compose up -d
docker compose down
docker compose logs -f
docker compose ps
```

#### NEVER Use (Deprecated)

```bash
# ❌ WRONG - Never use this
docker-compose up -d          # Outdated Python tool
docker-compose down           # No longer supported
docker-compose logs -f        # Will not work
```

#### Verification

Verify you have Docker Compose v2:

```bash
# Check version (v2 shows "Docker Compose version X.Y.Z")
docker compose version

# Should output something like:
# Docker Compose version v2.x.x
```

#### Installation

If you only have the old `docker-compose` tool:

```bash
# On macOS with Docker Desktop (recommended)
# Already included with Docker Desktop 4.0+

# On Linux, upgrade Docker:
sudo apt update && sudo apt upgrade docker-compose-plugin

# Or install Docker Compose v2 directly:
curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose
```

### Makefile Integration

The Makefile uses `docker-compose` command for compatibility. When running make targets, ensure your system provides `docker-compose` as either:

1. A shell alias to `docker compose` (recommended)
2. A symlink: `ln -s $(which docker) /usr/local/bin/docker-compose`
3. The Docker Compose v2 plugin directly

**Setup Alias (Optional but Recommended)**

Add to your shell configuration (`.bashrc`, `.zshrc`, etc.):

```bash
alias docker-compose='docker compose'
```

Then:

```bash
source ~/.zshrc  # or ~/.bashrc
make netatalk    # Now uses Docker Compose v2
```

---

## Project Architecture Overview

**throwback_mac** deploys three complementary services for vintage Mac support:

1. **Netatalk** (AFP/AppleShare server) - File sharing
2. **jrouter** (AppleTalk router) - Network routing
3. **macproxy_classic** (HTTP proxy) - Web access for vintage browsers

Plus supporting infrastructure:
- **MariaDB** - CNID database backend for Netatalk
- **Adminer** - Database administration UI

## Network Design

### Host Network Mode (Required for AppleTalk)

Services requiring direct network access to vintage Macs use host network mode:

- **netatalk** - Needs host network for AFP, Zeroconf, AppleTalk
- **jrouter** - Needs host network for EtherTalk packet handling

**Requirements**:
- `network_mode: host`
- `cap_add: NET_ADMIN` (netatalk) or `NET_RAW` (jrouter)
- Direct access to `/var/run/dbus` for Zeroconf

### Bridge Network Mode (Service Internal Communication)

Services not requiring direct AppleTalk access use bridge network:

- **cnid_db** (MariaDB) - Internal database
- **adminer** - Database UI
- **macproxy** - HTTP proxy

**Configuration**:
- Network name: `afp_network` (driver: bridge)
- Internal communication via service hostnames
- Port exposure for external access

### Cross-Network Communication Pattern

**Problem**: Netatalk (host mode) cannot resolve bridge network hostnames

**Solution**: Expose database port to host

```yaml
cnid_db:
  networks:
    - afp_network
  ports:
    - "3306:3306"  # Expose to host network

netatalk:
  network_mode: host
  environment:
    - AFP_CNID_SQL_HOST=localhost  # Connect via exposed port
```

**Why this works**:
- Netatalk (host mode) has access to host ports
- Database accessible via `localhost:3306`
- Database still on bridge network for other services
- No DNS resolution needed for cross-network connectivity

## Volume Management

### Persistent Data Volumes

```yaml
cnid_db_data:
  driver: local
  name: cnid_db_data  # Named volume for easy identification
```

Used by: MariaDB for database files

### Bind Mount Volumes

```yaml
volumes:
  - ./volumes/netatalk/share:/mnt/afpshare
  - ./volumes/netatalk/backup:/mnt/afpbackup
  - ./jrouter/jrouter.yaml:/etc/jrouter/jrouter.yaml:ro
  - ./macproxy/config.py:/app/config.py:ro
  - /var/run/dbus:/var/run/dbus  # Host D-Bus for Zeroconf
```

**Patterns**:
- Configuration files mounted read-only (`:ro`)
- Data directories mounted read-write
- Host system resources (D-Bus) bind-mounted when needed

## Service Dependencies & Startup Order

### Dependency Chain

```
docker-compose manages dependencies via 'depends_on' with health checks

netatalk:
  depends_on:
    cnid_db:
      condition: service_healthy

jrouter:
  depends_on:
    - netatalk

adminer:
  depends_on:
    - cnid_db
```

### Health Checks

```yaml
cnid_db:
  healthcheck:
    test: ["CMD", "mariadb-admin", "ping", "-h", "localhost"]
    interval: 10s
    timeout: 5s
    retries: 5
```

**Pattern**: Database health check ensures it's ready before dependent services start

### Make-Level Wait Logic

When make targets start services:

```makefile
docker-compose up -d cnid_db
sleep 5  # Wait for database to initialize
docker-compose up -d netatalk  # Start dependent service
```

**Why**: docker-compose `depends_on` with health checks ensures service readiness

## Container Configuration

### Image Selection

- **netatalk:latest** - Official Netatalk image with AFP support
- **mariadb:latest** - Latest MariaDB for reliability
- **gitea.drjosh.dev/josh/jrouter:latest** - jrouter from Dr. Josh's Gitea
- **rdmark/macproxy:latest** - macproxy_classic for vintage browser support
- **adminer:latest** - Lightweight database UI

### Restart Policies

```yaml
restart: unless-stopped
```

**Behavior**: Services restart automatically unless explicitly stopped (useful for production)

### Environment Variable Defaults

All variables have defaults to prevent Docker Compose failures:

```yaml
- AFP_USER=${AFP_USER:-macuser}
- AFP_PASS=${AFP_PASS:-changeme123}
- SERVER_NAME=${SERVER_NAME:-Throwback Mac}
- ATALKD_INTERFACE=${ATALKD_INTERFACE:-en0}
```

**Pattern**: `${VAR:-default}` syntax provides sensible fallback values

## Capability Management

### Netatalk Capabilities

```yaml
cap_add:
  - NET_ADMIN
```

Allows network interface configuration for AppleTalk binding

### jrouter Capabilities

```yaml
cap_add:
  - NET_RAW
```

Allows raw socket access for EtherTalk packet handling

## Port Mapping Strategy

```yaml
services:
  cnid_db:
    ports:
      - "3306:3306"  # Exposed for host network access
  
  adminer:
    ports:
      - "8081:8080"  # Database UI (internal)
  
  macproxy:
    ports:
      - "${MACPROXY_PORT:-5001}:5001"  # Configurable via env
```

**Patterns**:
- Database port exposed for host network connectivity
- Configuration ports use environment variables for customization
- Service ports are documented with their purpose

## Configuration File Organization

```
throwback_mac/
├── docker-compose.yml          # Main orchestration
├── .envrc.example             # Environment template
├── jrouter/
│   └── jrouter.yaml           # Router configuration
├── macproxy/
│   └── config.py              # Proxy extensions config
└── volumes/
    └── netatalk/
        ├── share/             # AFP share mount point
        └── backup/            # Time Machine mount point
```

## Testing & Validation

### Configuration Validation

```bash
docker-compose config          # Validate YAML syntax
docker-compose config --quiet  # Silent validation
```

### Service Health Verification

```bash
docker-compose ps              # Show all containers
docker-compose logs [service]  # View service logs
docker-compose exec [service] [cmd]  # Execute in container
```

### Network Connectivity Testing

```bash
docker inspect [network-name]  # Inspect network
docker exec [container] ping [host]  # Test connectivity
```

## Security Considerations

### Network Isolation

- Bridge network for internal services (not exposed)
- Host network necessary for AppleTalk (inbound access required)
- Database only accessible via exposed port (no bridge DNS)

### Data Protection

- Configuration secrets in `.envrc` (git-ignored)
- Passwords should be strong (minimum 12+ characters)
- Database accessible only via credentials

### Image Security

- Use specific image versions in production (not `latest`)
- Consider image scanning for vulnerabilities
- Monitor for security updates from upstream projects

## Advanced Patterns

### Multi-host Deployment

Current configuration is single-host. For multi-host:
- Use `network_mode: overlay` for swarm
- Use `external: true` for pre-existing networks
- Coordinate port mappings across hosts

### Health Check Extensions

To add custom health checks:

```yaml
service_name:
  healthcheck:
    test: ["CMD", "script-name"]
    interval: 30s
    timeout: 10s
    retries: 3
    start_period: 40s
```

### Volume Backup Strategy

```bash
docker run --rm -v cnid_db_data:/data -v $(pwd):/backup \
  alpine tar czf /backup/backup.tar.gz -C /data .
```

## Common Issues & Solutions

| Issue | Cause | Solution |
|-------|-------|----------|
| Netatalk can't connect to DB | Bridge DNS not accessible | Use localhost:3306 (host port) |
| AppleTalk not visible | Interface not set | Verify `ATALKD_INTERFACE` |
| Port already in use | Service or other process using port | Stop service or change port |
| Volume permission denied | Wrong ownership | Check `volumes/` directory permissions |
| D-Bus connection error | D-Bus not available on host | Ensure `/var/run/dbus/` exists |

## Monitoring & Operations

### Real-time Monitoring

```bash
docker-compose logs -f [service]  # Follow service logs
docker stats                      # Show container stats
docker system df                  # Show resource usage
```

### Regular Maintenance

```bash
docker system prune --volumes     # Clean unused resources
docker volume prune               # Clean unused volumes
docker image prune                # Clean unused images
```

### Backup Strategy

- Database volumes: Regular snapshots of `cnid_db_data`
- Share data: Regular backups of `volumes/netatalk/share/`
- Configurations: Version control all YAML and config files

## Future Considerations

### Scaling Services

- Add multiple netatalk instances with load balancing
- Use Docker Swarm or Kubernetes for orchestration
- Consider persistent storage (NFS, S3) for volumes

### Monitoring & Logging

- Integrate with ELK stack or similar for centralized logging
- Add Prometheus metrics collection
- Consider alerting for service failures

### High Availability

- Database replication for failover
- Multiple jrouter instances for redundancy
- Health check escalation policies
