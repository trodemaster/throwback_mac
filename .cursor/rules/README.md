# Cursor Rules for throwback_mac

This directory contains project-specific rules for AI agents working on the throwback_mac project.

## Available Rules

### 1. **markdown-files.md**
Defines how markdown documentation is organized and managed in this project.

**Key points**:
- Three core markdown files: Agents.md, IMPLEMENTATION.md, README.md
- Each has a specific purpose and scope
- Other specialized documentation files should not be duplicated
- Policy for creating new markdown files

**Use when**: Creating or updating markdown documentation

---

### 2. **service-management.md**
Describes the make-based service management patterns and architecture.

**Key points**:
- Service naming conventions (`make [service]`, `make [service]-clean`, etc.)
- Netatalk + database unity principle (managed as single unit)
- Service dependency chains
- Network architecture decisions
- Configuration management via environment variables

**Use when**: Adding or modifying make targets or service deployment logic

---

### 3. **docker-architecture.md**
Explains the Docker network design and container orchestration patterns.

**Key points**:
- Host network vs. bridge network usage
- Cross-network communication pattern (exposed ports)
- Volume management strategy
- Service dependencies and health checks
- Security considerations
- Troubleshooting guide

**Use when**: Working on Docker configuration, networking, or architecture changes

---

## Project Context

**throwback_mac** is a Docker-based deployment system for vintage Mac support featuring:
- Netatalk AFP server for file sharing
- jrouter for AppleTalk routing
- macproxy_classic for HTTP proxy access
- MariaDB CNID backend database
- Adminer database UI

Managed entirely through a comprehensive Makefile with 30+ targets.

## Documentation Standards

This project maintains clear documentation standards:

- **README.md**: Simple usage guide focused on make commands
- **Agents.md**: Strategic guidance for AI agents (this is your instruction file)
- **IMPLEMENTATION.md**: Current work in progress and short-term details
- **DEPLOYMENT_GUIDE.md**: Deep-dive deployment walkthrough
- **MAKEFILE_REFERENCE.md**: Complete command reference
- **MAKE_CHEATSHEET.md**: Quick 1-page lookup

## Using These Rules

When working on throwback_mac:

1. **For documentation changes** → Check **markdown-files.md**
2. **For service or make changes** → Check **service-management.md**
3. **For Docker/network changes** → Check **docker-architecture.md**

Ask clarifying questions when rules conflict with user requests, especially for documentation decisions.

## Project Files

- `Makefile` - Service control and orchestration (306 lines, 30+ targets)
- `docker-compose.yml` - Service definitions
- `.envrc.example` - Environment configuration template
- `jrouter/jrouter.yaml` - AppleTalk router configuration
- `macproxy/config.py` - HTTP proxy extensions
- `volumes/` - Persistent data storage

## Quick Links

- Main documentation: See README.md for simple overview
- Command reference: `make help` or see MAKEFILE_REFERENCE.md
- Quick lookup: See MAKE_CHEATSHEET.md
- Detailed deployment: See DEPLOYMENT_GUIDE.md
