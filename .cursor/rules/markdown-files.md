# Markdown File Management

## Core Markdown Files (Canonical Sources of Truth)

These three markdown files are the primary documentation and must be maintained according to their specific purposes:

### 1. **Agents.md** (Agent Instructions & Guidance)

**Purpose**: Serves as instructions and guidance for AI agents working on this project

**Content**:
- Agent responsibilities and workflow
- Technical context for decision-making
- Architecture notes and design principles
- Known issues and workarounds
- When to ask for clarification
- Development patterns and best practices

**Scope**: Strategic guidance for development

**Update**: When agent workflows, architecture, or major design decisions change

---

### 2. **Implementation.md** (Work in Progress & Short-term Details)

**Purpose**: Track work in progress and capture short-term operational details

**Content**:
- Current tasks and their status
- Recent changes and their rationale
- Known limitations or TODOs
- Testing notes and deployment status
- Short-term configuration changes
- Debugging information

**Scope**: Day-to-day development work

**Update**: Regularly as work progresses; can be temporary/ephemeral

**Note**: This file captures details that don't belong in long-term documentation

---

### 3. **README.md** (Project Description & Usage)

**Purpose**: Overview of project and how to use it via make commands

**Content**:
- Project description (1-2 sentences)
- Quick start guide
- Main make commands with brief descriptions
- Key features (bullet points)
- Links to detailed documentation
- Support/troubleshooting quick reference

**Scope**: Public-facing, kept simple and focused

**Style**: Concise, action-oriented, make-command centric

**Update**: When make commands change or project scope changes fundamentally

---

## Other Documentation Files

The following specialized documentation files exist and should NOT be duplicated:

- **DEPLOYMENT_GUIDE.md** - Step-by-step deployment walkthrough (deep dive)
- **MAKEFILE_REFERENCE.md** - Complete make command reference
- **MAKE_CHEATSHEET.md** - Quick 1-page make command lookup

These are reference documents that complement the core markdown files.

---

## Markdown File Creation Policy

### ✅ DO Create Markdown Files If:

1. Explicitly asked by user (with clear purpose stated)
2. Updating or creating one of the three core files (Agents.md, Implementation.md, README.md)
3. The documentation has a specific, well-defined purpose that doesn't fit into the three core files
4. User specifically requests a new documentation file

### ❌ DON'T Create Markdown Files If:

1. The content would fit into one of the three core files
2. It would duplicate information from DEPLOYMENT_GUIDE.md, MAKEFILE_REFERENCE.md, or MAKE_CHEATSHEET.md
3. The information is temporary or operational (should go in Implementation.md instead)
4. No specific user request has been made

### Before Creating a New Markdown File:

Always ask the user to confirm:

1. The purpose of the file
2. How it differs from existing documentation
3. Where users should look for this information
4. Whether this should be added to one of the three core files instead

---

## File Update Guidelines

### Agents.md

- Update when agent workflows or architectural decisions change
- Add new patterns or best practices as they emerge
- Include context for complex problems
- Format: Organized sections with clear headings

### Implementation.md

- Update frequently as work progresses
- Use short-term language ("currently", "working on", "TODO")
- Include status updates and blockers
- Can be messy/informal - focus on clarity over polish
- Clean up or archive old entries periodically

### README.md

- Keep to one screen of text when possible
- Focus on "how to use with make" as primary use case
- Link to detailed guides rather than including them
- Update when user-facing workflows change
- Maintain consistent make command formatting

---

## Project Context

**Project**: Docker deployment infrastructure for vintage Mac support

- **Primary Tool**: Make-based command interface
- **Services**: Netatalk (AFP), jrouter (AppleTalk), macproxy (HTTP proxy), MariaDB, Adminer
- **Key Feature**: Unified netatalk + database management (`make netatalk` starts both together)
- **Architecture**: Host-mode networking for AppleTalk, bridge network for other services

---

## Working With Documentation

When working on this project:

1. Refer to **README.md** for simple usage questions
2. Check **Implementation.md** for current work status
3. Consult **Agents.md** for architectural guidance
4. Use **MAKE_CHEATSHEET.md** or **MAKEFILE_REFERENCE.md** for command details
5. Reference **DEPLOYMENT_GUIDE.md** for detailed deployment steps

---

## Asking for Documentation Changes

**Valid requests**:
- "Update README.md to add this command"
- "Add this design decision to Agents.md"
- "Document this current issue in Implementation.md"
- "Create a new markdown file for X with these guidelines..."

**Needs clarification first**:
- "Create documentation for X" (which file? what purpose?)
- "Add this to the docs" (which file? core or supplementary?)
