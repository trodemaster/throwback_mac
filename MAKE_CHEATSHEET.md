# Quick Make Cheat Sheet

## Most Common Commands

```bash
# Everything - build and start all services
make

# Just AFP server (with required database)
make netatalk

# Full AppleTalk stack (AFP + router)
make jrouter

# Stop everything
make down

# Complete rebuild
make rebuild

# Watch logs
make logs

# Check status
make ps
```

## All Deployment Commands

```bash
make              # Build + start ALL services
make rebuild      # Clean + rebuild everything
make down         # Stop all services
make up           # Start services (no rebuild)
make ps           # Show status
make logs         # Follow all logs
make clean        # Stop + remove everything + volumes
```

## Service-Specific Commands

### Netatalk (AFP Server)
```bash
make netatalk           # Start netatalk + database
make netatalk-clean     # Stop netatalk + database
make netatalk-logs      # Watch netatalk logs
```

### jrouter (AppleTalk Router)
```bash
make jrouter            # Start jrouter + all deps
make jrouter-clean      # Stop jrouter only
make jrouter-logs       # Watch jrouter logs
```

### macproxy (HTTP Proxy)
```bash
make macproxy           # Start macproxy + database
make macproxy-clean     # Stop macproxy only
make macproxy-logs      # Watch macproxy logs
```

### Database (MariaDB)
```bash
make cnid-db            # Start database only
make cnid-db-clean      # Stop database only
make cnid-db-logs       # Watch database logs
```

### Adminer (DB UI)
```bash
make adminer            # Start adminer + database
make adminer-clean      # Stop adminer only
make adminer-logs       # Watch adminer logs
```

## Utility Commands

```bash
make help               # Show all commands with help
make validate           # Check docker-compose.yml syntax
make status             # Show detailed status + env vars
make health             # Count running services
make check              # Quick validation
make init-dirs          # Create volume directories
make show-structure     # Display project tree
make volume-list        # List Docker volumes
make volume-inspect     # Inspect database volume
make docs               # List documentation
make prune              # Clean unused Docker resources
make shell-check        # Check shell syntax
```

## Key Points

⚠️ **Important**: `make netatalk` automatically starts the database because netatalk cannot run without it. They are managed together.

✅ Use `make netatalk-clean` to stop both services together.

✅ Use `make cnid-db-clean` only if you need to manage database independently.

✅ All commands validate the docker-compose.yml before running.

✅ All commands show colored output with status messages.

## Real-World Examples

### Deploy everything fresh
```bash
make rebuild
```

### Deploy just AFP server
```bash
make netatalk
```

### Monitor what's running
```bash
make ps          # Quick status
make status      # Detailed status
make logs        # Live logs
```

### Restart services
```bash
make netatalk-clean && make netatalk
make jrouter-clean && make jrouter
```

### Connect from vintage Mac
1. Open Chooser
2. Select AppleShare
3. Connect to server (should see "Throwback Mac")
4. Enter username/password from .envrc
5. Mount the shares

### Stop everything
```bash
make down         # Keep volumes
make clean        # Remove everything
```

## File Organization

```
throwback_mac/
├── Makefile                 ← Service management
├── docker-compose.yml       ← Service definitions
├── .envrc.example          ← Configuration template
├── README.md               ← Overview
├── DEPLOYMENT_GUIDE.md     ← Detailed steps
├── MAKEFILE_REFERENCE.md   ← Command reference
├── jrouter/jrouter.yaml    ← Router config
├── macproxy/config.py      ← Proxy config
└── volumes/                ← Data storage
    └── netatalk/
        ├── share/
        └── backup/
```

## Get Help Anytime

```bash
make help                   # Full help with examples
make MAKEFILE_REFERENCE.md  # Read reference guide
cat README.md               # Overview
cat DEPLOYMENT_GUIDE.md     # Detailed deployment
```

---

**Everything you need in one directory!** 🎉
