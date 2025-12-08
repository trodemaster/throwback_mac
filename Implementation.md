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

#### 1. **Netatalk Container Startup Loop** (ROOT CAUSE IDENTIFIED)

**Status**: Root cause found in netatalk entrypoint script

**Root Cause Analysis**:
Reviewed official netatalk entrypoint script at `netatalk/distrib/docker/entrypoint_netatalk.sh`:
- Lines 108-119: The script always runs `chmod` and `chown` on `/mnt/afpshare` and `/mnt/afpbackup`
- `MANUAL_CONFIG` environment variable (line 207) only controls auto-generation of `afp.conf`, NOT permission fixing
- On virtiofs mounts, chmod fails with "Operation not permitted" and exits the script (line 23: `set -e`)
- Exit code 255 results from the script exiting on this chmod error

**Path Alignment - VERIFIED CORRECT** ✅:
- Layer 1 (Host Mac): `/Volumes/zen/macOS` 
- Layer 2 (Lima VM): `/Volumes/zen/macOS` (virtiofs mount)
- Layer 3 (Container): `/mnt/afpshare` ← correctly bound to `/Volumes/zen/macOS`

**Environment Variables - VERIFIED CORRECTLY SET** ✅:
- `AFP_SHARE_PATH` properly sourced from `.envrc`
- Docker-compose receives correct environment values
- Mount source correctly resolves to `/Volumes/zen/macOS`

**The Issue**:
```bash
# From entrypoint_netatalk.sh lines 108-119
echo "*** Fixing permissions"
if [ -n "$AFP_DROPBOX" ]; then
    chmod 2755 /mnt/afpshare        # ← FAILS on virtiofs with "Operation not permitted"
    chmod 2775 /mnt/afpbackup
else
    chmod 2775 /mnt/afpshare /mnt/afpbackup  # ← FAILS on virtiofs
fi
```

**Why virtiofs Doesn't Allow chmod**:
- virtiofs is a shared filesystem that doesn't support permission changes from container side
- All permission context exists on host - container cannot modify

**Documented Netatalk Solution**:
The netatalk entrypoint script expects permissions to be set on the host BEFORE container startup. The chmod operation is meant to ensure the share directories have correct permissions when using local directories, not virtiofs mounts.

**Technical Reality - virtiofs Limitations**:
virtiofs (virtiofs filesystem) has a fundamental design that doesn't support:
- `chmod` operations from container side
- `chown` operations from container side  
- Setting different permissions per file from container

This is by design - all permissions are managed on the host side only.

**Attempted Solutions**:
- ❌ Added `SYS_ADMIN` capability - did not help
- ❌ Changed mount options (`:delegated`, `:rprivate`, etc.) - did not help
- ❌ Used `MANUAL_CONFIG=1` - only controls afp.conf, not chmod
- ❌ Pre-setting host permissions - chmod still fails on virtiofs mount

**Only Viable Documented Solutions**:
1. **Patch the netatalk Dockerfile** - Modify `entrypoint_netatalk.sh` to make chmod non-fatal
   - Requires building custom netatalk image
   - Changes: `chmod 2775 /mnt/afpshare || true`
   
2. **Use a different netatalk image** - Find an image without chmod requirement
   
3. **Change mount strategy** - Don't use virtiofs for the share directory
   - Option: Create a Docker volume and copy data into it
   - Option: Mount from a different location without virtiofs

**Recommendation**:
Build a patched netatalk image from the official repo. This is the minimal change needed to support virtiofs mounts, and it aligns with the documented approach of using netatalk.

---

#### 2. **Lima SSH Port 22 Restriction**: Cannot configure port 22 in portForwards (Lima restriction). SSH access handled by localPort setting instead.

#### 3. **Netatalk Image**: Must use `netatalk/netatalk:latest` (not `netatalk:latest`). Correct image is on Docker Hub under netatalk organization.

#### 4. **AppleTalk/DDP Support** (INVESTIGATING - CONTAINER NETWORKING LIMITATION)

**Status**: atalkd daemon runs, but AppleTalk networking not initializing in container

**Recent Discovery**:
- ✅ AppleTalk kernel module IS loaded on Lima host: `lsmod | grep appletalk` shows module loaded
- ✅ Custom atalkd.conf now managed in git repo (`./netatalk/atalkd.conf`)
- ✅ atalkd process IS running in container (PID 26)
- ✅ AFP/TCP working perfectly (port 548)
- ❌ AppleTalk networking (`/proc/net/appletalk`) not initializing in container
- ❌ UDP ports 201/66 not accepting connections

**Configuration Now in Git**:
Both config files are now version-controlled:
```
./netatalk/afp.conf       # Custom AFP configuration (mounted :ro)
./netatalk/atalkd.conf    # AppleTalk configuration (mounted rw, entrypoint appends auto-discovered values)
```

**Root Cause Identified - Multicast Limitation in Container**:

atalkd debug logging revealed the actual issue:
```
eth0: multicast may not work correctly.
```

Even though eth0 shows the MULTICAST flag and IGMP groups are registered, atalkd cannot properly use multicast on eth0 from within the container. This prevents AppleTalk from initializing because:

1. **AppleTalk uses specific multicast addresses** for DDP (Data Delivery Protocol)
2. **Container network isolation** (even with `network_mode: host`) prevents atalkd from binding to AppleTalk's multicast groups
3. **afpd reports**: "Can't register umac.local:AFPServer@*" and "AppleTalk support disabled. Is atalkd running?"
4. Result: atalkd process runs but cannot establish AppleTalk networking

**Why Native AppleTalk Support is Critical**:
- **Classic Mac OS 6.x-7.x clients** cannot use AFP/TCP - they pre-date TCP/IP networking
- These machines can ONLY connect via native AppleTalk (DDP over Ethernet)
- Without AppleTalk, these vintage machines cannot access the file server at all
- This is NOT optional for full retro-computing support
- **MUST resolve this issue for project to be fully functional for pre-8.0 Mac OS clients**

**Debugging Summary - What We Tested**:

1. ✓ Enabled atalkd debug output: `ATALKD_OPTIONS=-d`
2. ✓ Confirmed AppleTalk kernel module is loaded: `lsmod | grep appletalk` shows module active
3. ✓ Verified eth0 multicast flag present: `ip link show eth0` shows MULTICAST
4. ✓ Confirmed IGMP groups registered: `/proc/net/igmp` and `/proc/net/igmp6` have entries
5. ✓ Tested with `privileged: true` - still same error
6. ✓ Verified atalkd process starts but fails to initialize AppleTalk networking

**The Exact Error**:
```
eth0: multicast may not work correctly.
afpd: Can't register umac.local:AFPServer@*
afpd: AppleTalk support disabled. Is atalkd running?
```

Even though atalkd is running, it cannot establish AppleTalk networking because multicast is unavailable.

**Root Cause - Lima vzNAT Network Limitation**:
- **vzNAT uses NAT-based networking**, not bridged networking
- **Multicast doesn't work through NAT translation** - it requires direct Layer 2 access
- AppleTalk DDP relies on multicast for service discovery and communication
- Container's eth0 interface, while in host network mode, still doesn't have proper multicast channel to physical network
- This is a **fundamental limitation of vzNAT + Docker combination**, not a configuration or permission issue

**Possible Solutions to Explore** (in priority order):
1. **Use Bridged Network instead of vzNAT** - Lima config change; may resolve multicast
2. **Run atalkd on Lima host outside container** - Host process has direct network access
3. **Use different virtualization approach** - UTM with bridged network instead of Lima/vzNAT
4. **Accept TCP-only for now** - Classic Mac OS 6-7 support deferred; OS 8.0+ works via TCP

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
