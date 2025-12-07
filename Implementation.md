# throwback_mac Implementation Status

## Current Work & Design Decisions

### Lima VM Networking Configuration

**Status**: Configured and tested

**Lima VM Setup** (~/.lima/default/lima.yaml):
- VM Type: vz (virtualization framework)
- Network: vzNAT (provides direct IP access, ~59 Gbits/sec throughput)
- Docker: Running in Lima VM with socket forwarding

**Port Forwarding for throwback_mac Services**:

External (0.0.0.0) - Network accessible:
- AFP (548/tcp) - Apple Filing Protocol for vintage Mac file sharing
- CUPS (631/tcp) - Printing support for vintage Mac clients

Internal (127.0.0.1) - Localhost only (security):
- MariaDB (3306/tcp) - Database backend
- Adminer (8081/tcp) - Database admin web UI
- macproxy (5001/tcp) - HTTP proxy for vintage browsers
- jrouter (9459/tcp) - AppleTalk router monitoring

System Services:
- Docker Socket (/var/run/docker.sock) - Unix socket forwarding
- SSH - Via lima.yaml localPort: 6666 (NOT configured in portForwards, Lima doesn't allow port 22)

**Key Design Decisions**:

1. **No SSH Port Forwarding**: Lima doesn't allow port 22 in portForwards. SSH access is already configured via lima.yaml's `ssh.localPort: 6666`.

2. **External AFP/CUPS**: AFP and CUPS ports exposed to 0.0.0.0 so vintage Mac clients on the network can connect.

3. **Localhost-Only Admin**: Database, Adminer, macproxy, and jrouter bound to 127.0.0.1 for security - only accessible from Mac host.

4. **Direct IP Access**: With vzNAT, services can be accessed directly by guest IP address, bypassing port forwarding rules.

**Testing**:
```bash
# Check port forwarding
nc -zv localhost 548              # AFP
nc -zv localhost 3306             # Database

# Get guest IP
limactl shell default ip addr show lima0

# Access services from Mac
open http://localhost:8081        # Adminer
curl http://localhost:5001        # macproxy test
```

---

### Docker Compose v2 Migration

**Status**: Complete

**Changes Made**:
1. Removed `version: '3.8'` from docker-compose.yml (obsolete in v2)
2. Fixed netatalk image: `netatalk:latest` → `netatalk/netatalk:latest`
3. Updated Makefile to use `docker compose` (v2 tool) instead of deprecated `docker-compose`
4. Added DOCKER_COMPOSE variable in Makefile for centralized tool reference

**Result**: 
- No version warnings
- Uses modern Docker Compose v2 (integrated into Docker CLI)
- Correct netatalk image from Docker Hub
- All 34 docker-compose commands now use v2 tool

---

### Service Configuration

**Netatalk + MariaDB Unity**:
- These services are managed as one unit
- `make netatalk` starts both netatalk + cnid_db
- `make netatalk-clean` stops and removes both
- Critical design: netatalk cannot function without database

**Environment Variables** (.envrc):
- All have sensible defaults for testing
- Database passwords MUST match (MARIADB_ROOT_PASSWORD == AFP_CNID_SQL_PASS)
- Network interfaces default to en0 (configurable)

**Adminer Service**:
- Optional development tool for database inspection
- Accessible at http://localhost:8081
- Can be disabled if not needed for production
- Lightweight (minimal resource usage)

---

### Cursor Rules Compliance

**Markdown File Management**:
- Three core files only: Agents.md, Implementation.md, README.md
- Removed LIMA_NETWORKING.md (violated rules - was unnecessary)
- Lima networking info now in this Implementation.md file
- Will not create additional markdown files without explicit request

**Service Management Pattern**:
- Documented in .cursor/rules/service-management.md
- Make targets follow [service], [service]-clean, [service]-logs pattern
- Netatalk + database unity principle
- Service dependencies with health checks

**Docker Architecture**:
- Documented in .cursor/rules/docker-architecture.md
- Host network for AppleTalk services (netatalk, jrouter)
- Bridge network for other services
- Database port 3306 exposed to host for cross-network connectivity

---

### Known Issues & Blockers

#### 1. **Netatalk Container Startup Loop** (ACTIVE)

**Status**: In progress - debugging

**Symptoms**:
- Netatalk container enters restart loop during startup
- Logs show: "Setting up environment" → "Setting up users and groups" → restart
- Container never reaches AFP daemon initialization
- afppasswd warning about 8-char password max (not the cause, just warning)

**Recent Changes**:
- Changed `AFP_CNID_SQL_HOST` from `localhost` to `127.0.0.1` to force TCP connection (not socket)
- Added `AFP_CNID_SQL_PORT=3306` environment variable
- Created `./netatalk/AppleVolumes.default` custom volume configuration to replace container defaults
- Fixed password mismatch: `MARIADB_ROOT_PASSWORD="xCBFDNRh"` now matches `AFP_CNID_SQL_PASS="xCBFDNRh"`
- Removed secondary AFP user (AFP_USER2/AFP_PASS2) from .envrc - part of Time Machine removal

**Previous Error** (before password fix):
```
Failed to connect to MySQL server: Access denied for user 'afpuser'@'172.19.0.1'
```

**Current Issue**:
- Container failing during entrypoint initialization (before MySQL connection even attempted)
- Environment variables may not be propagating correctly from direnv to docker-compose
- Possible issue: netatalk entrypoint script may require additional configuration

**AppleVolumes Configuration Created**:
```
/mnt/afpshare -name:"${SHARE_NAME:-Public}" -cnidscheme:mysql
```
This replaces the container's default configuration which included `/mnt/afpbackup` (Time Machine volume).

**Next Steps**:
- [ ] Investigate why container exits during "Setting up users and groups" phase
- [ ] Check if environment variables are being passed correctly to container
- [ ] Review netatalk entrypoint script for required variables
- [ ] Consider if entrypoint expects certain directories to exist
- [ ] Test with simpler configuration if needed

---

#### 2. **Lima SSH Port 22 Restriction**: Cannot configure port 22 in portForwards (Lima restriction). SSH access handled by localPort setting instead.

#### 3. **Netatalk Image**: Must use `netatalk/netatalk:latest` (not `netatalk:latest`). Correct image is on Docker Hub under netatalk organization.

---

### Recent Work Session

**Date**: 2025-12-07

**Objectives**:
1. Remove Time Machine configuration completely
2. Fix /mnt/afpshare mount path issues
3. Establish database connectivity
4. Test AFP share mounting from vintage Mac

**Changes Made**:
1. ✅ Removed AFP_USER2/AFP_PASS2 from .envrc.example (Time Machine user)
2. ✅ Updated AFP_SHARE_PATH to `/mnt/zen-macos` (Lima VM mount point)
3. ✅ Added AFP_CNID_SQL_PORT environment variable
4. ✅ Changed AFP_CNID_SQL_HOST from `localhost` to `127.0.0.1` (forces TCP)
5. ✅ Created AppleVolumes.default configuration file
6. ✅ Updated docker-compose.yml to mount custom AppleVolumes config
7. ✅ Fixed password mismatch in .envrc (MARIADB_ROOT_PASSWORD now matches AFP_CNID_SQL_PASS)
8. ✅ Updated Makefile to show command output (removed @ prefix from docker compose commands)

**Testing Status**:
- ❌ Netatalk container still not starting - stuck in initialization loop
- 🔧 Database container starts successfully and is healthy
- 🔧 Port forwarding to database confirmed working (3306 exposed)

**Vintage Mac Status**:
- Netatalk AFP server visible in Chooser but volumes not accessible (due to startup failure)
- AFP connection attempt fails (shares not available due to container restart loop)

---

### Quick Reference

**Get guest IP**:
```bash
limactl shell default ip addr show lima0
```

**Test connectivity from Mac**:
```bash
nc -zv localhost 548              # AFP
nc -zv localhost 3306             # Database
curl -I http://localhost:8081     # Adminer
```

**Access database from Mac**:
```bash
mysql -h localhost -u afpuser -p -D afp_db
```

**Start throwback_mac services**:
```bash
make netatalk                     # AFP server + DB
make jrouter                      # Full AppleTalk stack
make logs                         # Monitor logs
```

**Stop services**:
```bash
make down                         # Stop all
make netatalk-clean              # Stop netatalk + DB
```

---

## Makefile Command Reference

**Important**: The Makefile uses Docker Compose v2 (`docker compose` command, not deprecated `docker-compose`).

### Main Service Management

| Command | Purpose |
|---------|---------|
| `make` | Build and start ALL services |
| `make rebuild` | Clean + rebuild everything |
| `make down` | Stop all services |
| `make up` | Start services (no rebuild) |
| `make ps` | Show container status |
| `make logs` | Follow all logs |
| `make clean` | Stop + remove all containers/volumes |

### Service-Specific Targets

| Command | Starts | Notes |
|---------|--------|-------|
| `make netatalk` | Netatalk + cnid-db | Database **required** and included |
| `make jrouter` | jrouter + netatalk + cnid-db | All dependencies included |
| `make macproxy` | macproxy + cnid-db | MariaDB included |
| `make cnid-db` | MariaDB only | Standalone |
| `make adminer` | Adminer + cnid-db | MariaDB included |

**Critical Design**: `make netatalk` and `make netatalk-clean` manage both services as a unit since netatalk cannot function without the database.

### Service Cleanup

| Command | Removes |
|---------|---------|
| `make netatalk-clean` | Netatalk **+ cnid-db together** |
| `make jrouter-clean` | jrouter only |
| `make macproxy-clean` | macproxy only |
| `make cnid-db-clean` | MariaDB only (independent) |
| `make adminer-clean` | Adminer only |

### Service Logs

```bash
make netatalk-logs      # Netatalk AFP server
make jrouter-logs       # AppleTalk router
make macproxy-logs      # HTTP proxy
make cnid-db-logs       # MariaDB database
make adminer-logs       # Database admin UI
```

### Validation & Utilities

| Command | Purpose |
|---------|---------|
| `make validate` | Validate docker-compose.yml syntax |
| `make check` | Quick configuration check |
| `make health` | Count running services |
| `make shell-check` | Verify shell script syntax |
| `make init-dirs` | Create volume directories |
| `make show-structure` | Display project directory tree |
| `make docs` | List documentation files |
| `make volume-list` | List Docker volumes for throwback_mac |
| `make volume-inspect` | Inspect cnid_db_data volume |
| `make prune` | Clean unused Docker resources |

### Common Workflows

**Fresh Deployment**:
```bash
make rebuild              # Clean + build + start everything
# or step-by-step:
make clean && make && make logs
```

**Deploy Just Netatalk**:
```bash
make netatalk             # Starts netatalk + database
make ps                   # Verify running
```

**Deploy Full AppleTalk Stack**:
```bash
make jrouter              # Starts jrouter + netatalk + cnid-db
make logs                 # Monitor startup
```

**Monitor & Troubleshoot**:
```bash
make ps                   # Quick status
make netatalk-logs        # Watch specific service
make status               # Detailed status + env vars
```

**Restart Services**:
```bash
make netatalk-clean && make netatalk    # Restart netatalk + db
```

---

## Deployment Process

### Pre-Deployment Checklist

1. **Copy and customize .envrc**:
   ```bash
   cp .envrc.example .envrc
   # Edit with your desired configuration
   direnv allow
   ```

2. **Verify environment variables**:
   ```bash
   env | grep AFP_      # Should show all AFP settings
   env | grep MARIADB_  # Should show database settings
   ```

3. **Critical**: Database passwords MUST match:
   ```bash
   [ "$MARIADB_ROOT_PASSWORD" = "$AFP_CNID_SQL_PASS" ] && echo "OK" || echo "MISMATCH - FIX THIS"
   ```

4. **Check Docker is running**:
   ```bash
   docker --version
   docker ps  # Should not error
   ```

### Deployment Steps

1. **Start all services**:
   ```bash
   make              # or: make rebuild
   ```

2. **Wait for health checks**:
   ```bash
   make ps           # Check status
   make logs         # Monitor logs
   ```

3. **Verify startup**:
   ```bash
   docker-compose ps # All containers should be "Up"
   ```

### Common Troubleshooting During Deployment

**Services won't start**:
```bash
make validate          # Check configuration
make logs              # Review all logs
env | grep AFP_        # Verify environment
```

**Database connection failed**:
```bash
# Check MariaDB is healthy
make ps

# Verify passwords match (see Pre-Deployment Checklist)

# Check database logs
make cnid-db-logs
```

**Port already in use**:
```bash
make down              # Stop all services
# Then restart
make
```

**Container crashes during startup**:
```bash
# View detailed error logs
docker-compose logs netatalk --tail=100
docker-compose logs cnid_db --tail=100

# Check resource availability
docker system df
```

---

## Testing with Vintage Mac

### Network Setup

1. Ensure vintage Mac is on same network as Docker host
2. Test connectivity: `ping [host-ip]`
3. Verify AppleTalk is enabled (System 7 or earlier)

### Mount AFP Share

1. Open Chooser on vintage Mac
2. Select AppleShare icon
3. Select zone (should show configured zone name)
4. Select server (should show SERVER_NAME)
5. Enter username/password from .envrc
6. Mount desired shares

### Verify Access

- Shares should appear on desktop
- Files should be readable/writable
- Try creating a test file
- Check file appears on host
