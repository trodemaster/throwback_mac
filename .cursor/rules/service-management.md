# Service Management & Make Patterns

## Make Command Structure

### Service Naming Convention

Services are controlled via make targets following this pattern:

```
make [service]           # Start service + dependencies
make [service]-clean     # Stop + remove service
make [service]-logs      # Follow service logs
```

### Available Services

1. **netatalk** - AFP file server
   - `make netatalk` - Start netatalk + cnid-db (UNIFIED)
   - `make netatalk-clean` - Remove both netatalk and cnid-db
   - `make netatalk-logs` - Watch netatalk logs

2. **jrouter** - AppleTalk router
   - `make jrouter` - Start jrouter + netatalk + cnid-db (full dependency chain)
   - `make jrouter-clean` - Remove jrouter only
   - `make jrouter-logs` - Watch jrouter logs

3. **macproxy** - HTTP proxy for vintage browsers
   - `make macproxy` - Start macproxy + cnid-db
   - `make macproxy-clean` - Remove macproxy only
   - `make macproxy-logs` - Watch macproxy logs

4. **cnid-db** - MariaDB database (standalone)
   - `make cnid-db` - Start database only
   - `make cnid-db-clean` - Stop database only
   - `make cnid-db-logs` - Watch database logs

5. **adminer** - Database web UI
   - `make adminer` - Start adminer + cnid-db
   - `make adminer-clean` - Remove adminer only
   - `make adminer-logs` - Watch adminer logs

## Critical Design Decisions

### Netatalk + Database Unity

**Rule**: Netatalk and cnid-db are managed as a single unit

**Why**: Netatalk cannot function without the database. Keeping them together:
- Prevents accidentally running netatalk without database
- Simplifies user experience
- Makes deployment more predictable
- Reduces support issues

**Implementation**:
- `make netatalk` starts both services
- `make netatalk-clean` removes both services
- Users should NOT use `make cnid-db` for netatalk deployments

**Exception**: Advanced users can manage database independently if needed via `make cnid-db` and `make cnid-db-clean`

### Service Dependencies

Services automatically manage their dependencies:

```
make jrouter    → starts: cnid-db → netatalk → jrouter
make netatalk   → starts: cnid-db → netatalk
make macproxy   → starts: cnid-db → macproxy
```

**Pattern**: Each service target waits for its dependencies to be healthy before starting

### Main Global Targets

```
make              # Build + start ALL services
make rebuild      # Clean + rebuild everything
make down         # Stop all services
make clean        # Stop + remove everything
make validate     # Check configuration
make ps           # Show status
make logs         # Follow all logs
```

## Network Architecture

### Host Network Services
- **netatalk** - Requires host network for AppleTalk
- **jrouter** - Requires host network for EtherTalk

### Bridge Network Services
- **cnid_db** - MariaDB (port 3306 exposed to host)
- **adminer** - Web UI (port 8081)
- **macproxy** - HTTP proxy (port 5001)

### Network Connectivity

**Critical**: Netatalk (host mode) connects to MariaDB via `localhost:3306`
- Database port is exposed to host network
- Hostname default: `localhost` (not `cnid_db`)
- Connection type: Host network → exposed port

## Configuration via Environment

Services are configured through environment variables in `.envrc`:

**Netatalk Configuration**:
- `AFP_USER`, `AFP_PASS` - Primary user credentials
- `AFP_USER2`, `AFP_PASS2` - Secondary user (optional)
- `AFP_GROUP` - Unix group name
- `SERVER_NAME` - AFP server display name
- `SHARE_NAME`, `SHARE_NAME2` - Volume names
- `ATALKD_INTERFACE` - Network interface (default: en0)

**Database Configuration**:
- `MARIADB_ROOT_PASSWORD` - Root password
- `AFP_CNID_SQL_PASS` - AFP user password (MUST match MARIADB_ROOT_PASSWORD)
- `AFP_CNID_SQL_HOST` - Database hostname (default: localhost)

**jrouter Configuration**:
- `JROUTER_INTERFACE` - Network interface (default: en0)

**All variables have sensible defaults** - users can start with `make` without configuration

## Makefile Maintenance

### When Adding New Targets

1. Follow the `[service]`, `[service]-clean`, `[service]-logs` pattern
2. Include validation (run `make validate` first)
3. Add proper error handling with `2>/dev/null || true`
4. Include colored output via `$(BLUE)`, `$(GREEN)`, `$(RED)` variables
5. Update help target with description
6. Add to .PHONY declaration

### When Modifying Service Startup

1. Maintain dependency chains (services wait for dependencies)
2. Use `sleep` for service readiness (typical: 5s for database, 3s for other services)
3. Always show `make ps` output after startup
4. Preserve the netatalk + database unity principle

### Command Output Standards

All make commands should:
- Use colored output for readability
- Show clear status messages (✓ for success, ✗ for errors)
- Validate configuration before operations
- Handle errors gracefully
- Display helpful next steps

## Validation & Health Checks

### Pre-flight Checks

Before starting services, make automatically:
- Validates docker-compose.yml syntax
- Checks environment variables
- Verifies Docker daemon is running

### Service Health Checks

Services include health checks in docker-compose.yml:
- Database has mariadb-admin ping check (10s interval, 5s timeout, 5 retries)
- Netatalk waits for database health before starting
- jrouter waits for netatalk before starting

## Troubleshooting Pattern

When services fail to start:

1. `make validate` - Check configuration syntax
2. `make logs` - Check service logs for errors
3. `make ps` - Verify which services are running
4. `make status` - Show environment variables being used
5. Check `.envrc` for missing required variables

## Documentation Links

- See **MAKEFILE_REFERENCE.md** for complete command reference
- See **MAKE_CHEATSHEET.md** for quick 1-page lookup
- See **README.md** for simple usage guide
