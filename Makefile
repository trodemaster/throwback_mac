.PHONY: help build up down logs ps clean rebuild \
        netatalk netatalk-logs netatalk-clean \
        jrouter jrouter-logs jrouter-clean \
        macproxy macproxy-logs macproxy-clean \
        cnid-db cnid-db-logs cnid-db-clean \
        adminer adminer-logs adminer-clean \
        validate shell-check

# Default target
.DEFAULT_GOAL := help

# Docker Compose v2 (modern tool, integrated into Docker CLI)
# NEVER use the deprecated docker-compose command
DOCKER_COMPOSE := docker compose

# Colors for output
RED := \033[0;31m
GREEN := \033[0;32m
YELLOW := \033[0;33m
BLUE := \033[0;34m
NC := \033[0m

# ============================================================================
# DIRECTORY WORKAROUND - Handle running from /Users/blake/code/throwback_mac
# ============================================================================
# If pwd is /Users/blake/code/throwback_mac, change to correct location
CORRECT_DIR := /Users/blake/Developer/throwback_mac
CURRENT_DIR := $(shell pwd)
ifeq ($(CURRENT_DIR),/Users/blake/code/throwback_mac)
  $(shell cd $(CORRECT_DIR))
  $(info $(YELLOW)⚠ Switched from /Users/blake/code/throwback_mac to $(CORRECT_DIR)$(NC))
endif

# ============================================================================
# HELP TARGET
# ============================================================================

help:
	@echo "$(BLUE)Throwback Mac Docker Compose Management$(NC)"
	@echo ""
	@echo "$(GREEN)Main Targets:$(NC)"
	@echo "  make              - Build and start all services"
	@echo "  make up           - Start all services"
	@echo "  make down         - Stop all services"
	@echo "  make rebuild      - Clean and rebuild all services"
	@echo "  make clean        - Stop and remove all containers/volumes"
	@echo "  make ps           - Show container status"
	@echo "  make logs         - Show logs from all services (follow mode)"
	@echo ""
	@echo "$(GREEN)Service-Specific Targets:$(NC)"
	@echo "  make netatalk     - Build and start netatalk + cnid-db (database required)"
	@echo "  make jrouter      - Build and start jrouter + dependencies"
	@echo "  make macproxy     - Build and start macproxy + dependencies"
	@echo "  make cnid-db      - Build and start cnid-db (MariaDB) only"
	@echo "  make adminer      - Build and start adminer + dependencies"
	@echo ""
	@echo "$(GREEN)Service Cleanup Targets:$(NC)"
	@echo "  make netatalk-clean  - Stop and remove netatalk + cnid-db"
	@echo "  make jrouter-clean   - Stop and remove jrouter container"
	@echo "  make macproxy-clean  - Stop and remove macproxy container"
	@echo "  make cnid-db-clean   - Stop and remove cnid-db container only"
	@echo "  make adminer-clean   - Stop and remove adminer container"
	@echo ""
	@echo "$(GREEN)Service Logs:$(NC)"
	@echo "  make netatalk-logs   - Show netatalk logs (follow)"
	@echo "  make jrouter-logs    - Show jrouter logs (follow)"
	@echo "  make macproxy-logs   - Show macproxy logs (follow)"
	@echo "  make cnid-db-logs    - Show cnid-db logs (follow)"
	@echo "  make adminer-logs    - Show adminer logs (follow)"
	@echo ""
	@echo "$(GREEN)Utility Targets:$(NC)"
	@echo "  make validate     - Validate docker-compose.yml"
	@echo "  make shell-check  - Check shell script syntax"
	@echo ""
	@echo "$(YELLOW)Examples:$(NC)"
	@echo "  make                 # Build and start all services"
	@echo "  make netatalk        # Start just netatalk + deps"
	@echo "  make netatalk-clean  # Stop netatalk"
	@echo "  make logs            # Follow all service logs"
	@echo "  make rebuild         # Full clean rebuild"

# ============================================================================
# VALIDATION TARGETS
# ============================================================================

validate:
	@echo "$(BLUE)Validating docker-compose.yml...$(NC)"
	$(DOCKER_COMPOSE) config > /dev/null && echo "$(GREEN)✓ Configuration valid$(NC)" || echo "$(RED)✗ Configuration invalid$(NC)"

shell-check:
	@echo "$(BLUE)Checking shell script syntax...$(NC)"
	@if command -v shellcheck &> /dev/null; then \
		echo "$(GREEN)✓ shellcheck found$(NC)"; \
	else \
		echo "$(YELLOW)⚠ shellcheck not installed (brew install shellcheck)$(NC)"; \
	fi

# ============================================================================
# MAIN TARGETS - ALL SERVICES
# ============================================================================

build: validate
	@echo "$(BLUE)Building all services...$(NC)"
	$(DOCKER_COMPOSE) build

up: validate
	@echo "$(BLUE)Starting all services...$(NC)"
	$(DOCKER_COMPOSE) up -d
	@echo "$(GREEN)✓ All services started$(NC)"
	@echo ""
	@make ps

down:
	@echo "$(BLUE)Stopping all services...$(NC)"
	$(DOCKER_COMPOSE) down
	@echo "$(GREEN)✓ All services stopped$(NC)"

ps:
	@echo "$(BLUE)Service Status:$(NC)"
	$(DOCKER_COMPOSE) ps

logs:
	$(DOCKER_COMPOSE) logs -f

clean: down
	@echo "$(RED)Removing containers, networks, and volumes...$(NC)"
	$(DOCKER_COMPOSE) down --volumes
	@echo "$(GREEN)✓ All containers and volumes removed$(NC)"

rebuild: clean build up
	@echo "$(GREEN)✓ Rebuild complete$(NC)"

# ============================================================================
# NETATALK AFP SERVER
# ============================================================================

netatalk: validate
	@echo "$(BLUE)Building and starting netatalk (+ dependencies)...$(NC)"
	$(DOCKER_COMPOSE) up -d cnid_db
	@echo "$(YELLOW)Waiting for database to be ready...$(NC)"
	@sleep 5
	$(DOCKER_COMPOSE) up -d netatalk
	@echo "$(GREEN)✓ Netatalk started$(NC)"
	@echo ""
	@make ps

netatalk-clean:
	@echo "$(RED)Stopping netatalk and cnid-db...$(NC)"
	$(DOCKER_COMPOSE) stop netatalk cnid_db 2>/dev/null || true
	$(DOCKER_COMPOSE) rm -f netatalk cnid_db 2>/dev/null || true
	@echo "$(GREEN)✓ Netatalk and cnid-db removed$(NC)"

netatalk-logs:
	$(DOCKER_COMPOSE) logs -f netatalk

# ============================================================================
# JROUTER APPLETALK ROUTER
# ============================================================================

jrouter: validate
	@echo "$(BLUE)Building and starting jrouter (+ dependencies)...$(NC)"
	$(DOCKER_COMPOSE) up -d cnid_db
	@echo "$(YELLOW)Waiting for database to be ready...$(NC)"
	@sleep 5
	$(DOCKER_COMPOSE) up -d netatalk
	@echo "$(YELLOW)Waiting for netatalk to be ready...$(NC)"
	@sleep 3
	$(DOCKER_COMPOSE) up -d jrouter
	@echo "$(GREEN)✓ jrouter started (with netatalk + cnid-db)$(NC)"
	@echo ""
	@make ps

jrouter-clean:
	@echo "$(RED)Stopping jrouter...$(NC)"
	$(DOCKER_COMPOSE) stop jrouter 2>/dev/null || true
	$(DOCKER_COMPOSE) rm -f jrouter 2>/dev/null || true
	@echo "$(GREEN)✓ jrouter removed$(NC)"

jrouter-logs:
	$(DOCKER_COMPOSE) logs -f jrouter

# ============================================================================
# MACPROXY HTTP PROXY
# ============================================================================

macproxy: validate
	@echo "$(BLUE)Building and starting macproxy (+ dependencies)...$(NC)"
	$(DOCKER_COMPOSE) up -d cnid_db
	@echo "$(YELLOW)Waiting for database to be ready...$(NC)"
	@sleep 5
	$(DOCKER_COMPOSE) up -d macproxy
	@echo "$(GREEN)✓ macproxy started$(NC)"
	@echo ""
	@make ps

macproxy-clean:
	@echo "$(RED)Stopping macproxy...$(NC)"
	$(DOCKER_COMPOSE) stop macproxy 2>/dev/null || true
	$(DOCKER_COMPOSE) rm -f macproxy 2>/dev/null || true
	@echo "$(GREEN)✓ macproxy removed$(NC)"

macproxy-logs:
	$(DOCKER_COMPOSE) logs -f macproxy

# ============================================================================
# CNID DATABASE (MARIADB)
# ============================================================================

cnid-db: validate
	@echo "$(BLUE)Building and starting cnid-db (MariaDB)...$(NC)"
	$(DOCKER_COMPOSE) up -d cnid_db
	@echo "$(YELLOW)Waiting for database to be ready...$(NC)"
	@sleep 5
	@echo "$(GREEN)✓ cnid-db started$(NC)"
	@echo ""
	@make ps

cnid-db-clean:
	@echo "$(RED)Stopping cnid-db...$(NC)"
	$(DOCKER_COMPOSE) stop cnid_db 2>/dev/null || true
	$(DOCKER_COMPOSE) rm -f cnid_db 2>/dev/null || true
	@echo "$(GREEN)✓ cnid-db removed$(NC)"

cnid-db-logs:
	$(DOCKER_COMPOSE) logs -f cnid_db

# ============================================================================
# ADMINER DATABASE UI
# ============================================================================

adminer: validate
	@echo "$(BLUE)Building and starting adminer (+ dependencies)...$(NC)"
	$(DOCKER_COMPOSE) up -d cnid_db
	@echo "$(YELLOW)Waiting for database to be ready...$(NC)"
	@sleep 5
	$(DOCKER_COMPOSE) up -d adminer
	@echo "$(GREEN)✓ adminer started$(NC)"
	@echo "$(BLUE)Access Adminer at: http://localhost:8081$(NC)"
	@echo ""
	@make ps

adminer-clean:
	@echo "$(RED)Stopping adminer...$(NC)"
	$(DOCKER_COMPOSE) stop adminer 2>/dev/null || true
	$(DOCKER_COMPOSE) rm -f adminer 2>/dev/null || true
	@echo "$(GREEN)✓ adminer removed$(NC)"

adminer-logs:
	$(DOCKER_COMPOSE) logs -f adminer

# ============================================================================
# UTILITY TARGETS
# ============================================================================

.PHONY: status check health test

status:
	@echo "$(BLUE)=== Throwback Mac Service Status ===$(NC)"
	@echo ""
	@make ps
	@echo ""
	@echo "$(BLUE)=== Environment Variables ===$(NC)"
	@env | grep -E '^AFP_|^MARIADB_|^JROUTER_|^MACPROXY_|^ATALKD_|^TZ_' | sort || echo "$(YELLOW)No environment variables set$(NC)"

check: validate
	@echo "$(GREEN)✓ Configuration validated$(NC)"

health:
	@echo "$(BLUE)Checking service health...$(NC)"
	@$(DOCKER_COMPOSE) ps --services --filter "status=running" | wc -l
	@echo "services running"

# ============================================================================
# DOCKER SYSTEM MANAGEMENT
# ============================================================================

.PHONY: prune volume-list volume-inspect

prune:
	@echo "$(RED)Cleaning up unused Docker resources...$(NC)"
	@docker system prune --volumes -f
	@echo "$(GREEN)✓ Cleanup complete$(NC)"

volume-list:
	@echo "$(BLUE)Docker volumes for throwback_mac:$(NC)"
	@docker volume ls | grep throwback || echo "No volumes found"

volume-inspect:
	@echo "$(BLUE)Inspecting cnid_db_data volume...$(NC)"
	@docker volume inspect cnid_db_data

# ============================================================================
# DIRECTORY STRUCTURE
# ============================================================================

.PHONY: init-dirs show-structure

init-dirs:
	@echo "$(BLUE)Creating required directories...$(NC)"
	@mkdir -p volumes/netatalk/{share,backup}
	@mkdir -p jrouter macproxy
	@echo "$(GREEN)✓ Directories created$(NC)"

show-structure:
	@echo "$(BLUE)Project Structure:$(NC)"
	@tree -L 2 -a 2>/dev/null || find . -maxdepth 2 -type f -o -type d | sort

# ============================================================================
# DOCUMENTATION
# ============================================================================

.PHONY: docs

docs:
	@echo "$(BLUE)Documentation Files:$(NC)"
	@ls -1 *.md 2>/dev/null || echo "No markdown files found"
	@echo ""
	@echo "$(BLUE)Key Documentation:$(NC)"
	@echo "  - README.md           - Overview and quick start"
	@echo "  - DEPLOYMENT_GUIDE.md - Detailed deployment steps"
	@echo ""
	@echo "$(BLUE)View with:$(NC)"
	@echo "  cat README.md"
	@echo "  cat DEPLOYMENT_GUIDE.md"
