# Throwback Mac Makefile Quick Reference

## Overview

The Makefile provides a convenient interface for managing throwback_mac services using simple `make` commands instead of complex `docker-compose` commands.

## Quick Start

```bash
# View all available commands
make help

# Start everything
make

# Start just netatalk (with database)
make netatalk

# Start just jrouter (with netatalk)
make jrouter

# Stop everything
make down

# View logs
make logs

# Stop and clean everything
make clean

# Full rebuild (clean + rebuild)
make rebuild
```

## Command Categories

### Main Service Management

| Command | Purpose |
|---------|---------|
| `make` | Build and start all services |
| `make up` | Start all services (no build) |
| `make down` | Stop all services |
| `make ps` | Show container status |
| `make logs` | Follow logs from all services |
| `make status` | Show detailed status + environment |
| `make clean` | Stop and remove all containers/volumes |
| `make rebuild` | Full clean and rebuild |

### Individual Service Start (with dependencies)

| Command | Starts | Dependencies |
|---------|--------|--------------|
| `make netatalk` | Netatalk + cnid-db | **Required**: MariaDB included |
| `make jrouter` | jrouter + netatalk + cnid-db | **Required**: All netatalk deps included |
| `make macproxy` | macproxy + cnid-db | MariaDB |
| `make cnid-db` | MariaDB only | None |
| `make adminer` | Adminer + cnid-db | MariaDB |

**Important**: `make netatalk` automatically starts the database (cnid-db) since netatalk cannot function without it. They are always managed together.

### Individual Service Cleanup

| Command | Removes |
|---------|---------|
| `make netatalk-clean` | **Netatalk + cnid-db together** (database included) |
| `make jrouter-clean` | jrouter container only |
| `make macproxy-clean` | macproxy container only |
| `make cnid-db-clean` | MariaDB container only (independent cleanup) |
| `make adminer-clean` | Adminer container only |

**Note**: `make netatalk-clean` removes both netatalk and cnid-db since they're a managed unit.

### Individual Service Logs

| Command | Shows logs from |
|---------|-----------------|
| `make netatalk-logs` | Netatalk service |
| `make jrouter-logs` | jrouter service |
| `make macproxy-logs` | macproxy service |
| `make cnid-db-logs` | MariaDB database |
| `make adminer-logs` | Adminer UI |

### Validation & Checks

| Command | Purpose |
|---------|---------|
| `make validate` | Validate docker-compose.yml syntax |
| `make check` | Quick configuration check |
| `make health` | Show count of running services |
| `make shell-check` | Verify shell script syntax |

### Utility Commands

| Command | Purpose |
|---------|---------|
| `make init-dirs` | Create required volume directories |
| `make show-structure` | Display project directory tree |
| `make docs` | List documentation files |
| `make volume-list` | List Docker volumes for throwback_mac |
| `make volume-inspect` | Inspect cnid_db_data volume details |
| `make prune` | Clean up unused Docker resources |

## Common Workflows

### Fresh Deployment

```bash
# Start with a clean slate
make rebuild

# Or step-by-step
make clean
make
```

### Deploy Just Netatalk (with DB)

```bash
# Netatalk + cnid-db are started together as one unit
make netatalk

# Both services are now running
make ps
```

### Deploy Full AppleTalk Stack

```bash
# This starts: cnid-db → netatalk → jrouter (all dependencies)
make jrouter

# All three services are now running
make ps
```

### Restart Netatalk

```bash
# This removes BOTH netatalk and cnid-db
make netatalk-clean

# This restarts them together
make netatalk

# They're both running again
make ps
```

### Monitor Service

```bash
# Watch netatalk logs in real-time
make netatalk-logs

# Watch all service logs
make logs
```

### Check System Status

```bash
# See what's running
make ps

# Detailed status with environment variables
make status
```

### Independent Database Cleanup

```bash
# If you need to remove ONLY the database (keeping other services)
# Use the independent cleanup command
make cnid-db-clean

# This does NOT affect netatalk - use make netatalk-clean to remove both together
```

## Behind the Scenes

The Makefile uses Docker Compose but simplifies commands:

```bash
# Instead of typing:
docker-compose up -d cnid_db && sleep 5 && docker-compose up -d netatalk

# Just type:
make netatalk
```

Features:
- Automatic validation of docker-compose.yml before operations
- Dependency management (waits for services to be ready)
- Service health checks
- Colored output for better readability
- Error handling and fallback commands
- Helpful messages at each step

## Troubleshooting

### Docker daemon not running
```
Error: Error while fetching server API version
```
**Solution**: Start Docker Desktop or your Docker daemon

### Configuration validation fails
```
Error: Configuration invalid
```
**Solution**: Check docker-compose.yml and .envrc settings
```bash
make validate  # Shows what's wrong
```

### Services won't start
```bash
# Check detailed logs
make logs

# Check individual service
make netatalk-logs

# Verify environment
make status
```

### Port already in use
```
Error: port 548 already in use
```
**Solution**: Stop conflicting services
```bash
make down
# Or stop just one service
make netatalk-clean
```

## Environment Variables

The Makefile respects your .envrc configuration. Required variables:

- `AFP_USER` - AFP server username
- `AFP_PASS` - AFP server password
- `AFP_GROUP` - Unix group for AFP users
- `MARIADB_ROOT_PASSWORD` - Database root password
- `AFP_CNID_SQL_PASS` - Database AFP user password (must match MARIADB_ROOT_PASSWORD)
- `ATALKD_INTERFACE` - Network interface for AppleTalk (default: en0)
- `JROUTER_INTERFACE` - Network interface for jrouter (default: en0)

See `.envrc.example` for template and configuration instructions.

## Tips & Tricks

### Quick service availability check
```bash
make health
```

### Inspect database volume
```bash
make volume-inspect
```

### View project structure
```bash
make show-structure
```

### Get help anytime
```bash
make help
```

### Run multiple commands
```bash
# Chain make commands
make clean && make && make logs

# Or use make rebuild (same as clean + build + up)
make rebuild
```

## Integration with Scripts

The Makefile output is color-coded and properly formatted for CI/CD pipelines:

```bash
#!/bin/bash
# In your deployment script
cd throwback_mac
make validate || exit 1
make rebuild || exit 1
make health || exit 1
```

## For More Information

- Full deployment steps: See `DEPLOYMENT_GUIDE.md`
- Service configuration: See `README.md`
- Docker Compose file: `docker-compose.yml`
- Environment template: `.envrc.example`
