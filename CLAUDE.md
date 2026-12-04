# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

---

## Quick Start

**chelo-harness** is a Coding-Agent Runtime built on **Spec-First methodology** with Daily Scrum synchronization, contract-driven development (OpenAPI + Prism + Hurl), and governance gates. It supports multiple agent engines: **Antigravity CLI (AGY)**, **OpenCode**, and **Claude Code CLI**, launched through the unified `run_agent_command(engine, prompt, interactive)` dispatcher. Engine priority is user-configurable (see "Agent Engine Order" below) with hot fallback to the next engine on failure.

```bash
# Install (one-liner)
curl -fsSL https://raw.githubusercontent.com/jmrodev/chelo-harness/main/install.sh | bash

# Verify installation
chelo-harness doctor
```

---

## Core Commands

| Command | Description |
|---------|-------------|
| `chelo-harness init` | Initialize a new project (git, docs/, tests/, openapi.yaml, CI) |
| `chelo-harness mock` | Start Prism Mock Server on `:4010` |
| `chelo-harness proxy [url]` | Start Prism Proxy validator against backend on `:8000` |
| `chelo-harness test` | Run Hurl contract tests (`*.hurl`) |
| `chelo-harness gate` | Run Quality Gate (10-file limit + tests) |
| `chelo-harness commit "<msg>"` | Commit with governance validation |
| `chelo-harness doctor` | Diagnose tools with installed versions, broken binaries, and new-release checks |
| `chelo-harness setup` | Configure API keys (Gemini, Anthropic, OpenAI, Slack) and agent engine order |
| `chelo-harness update` | Re-download harness files and upgrade pinned tools (Hurl, Prism, gh) |
| `chelo-harness --version` | Print harness version (`CH_VERSION` constant in `bin/chelo-harness`) |
| `chelo-harness agent <role>` | Launch confined agent (story, spec, qa, front, back, git) |
| `chelo-harness board [init\|open]` | Initialize or open Daily Board |
| `chelo-harness sync` | Daily Scrum sync (Slack + GitHub Milestones) |
| `chelo-harness story` | Start BDD story interview (Story-Agent) |

---

## Architecture Overview (Spec-First Pipeline)

```
Developer → Lead-Architect → Story-Agent → Spec-Architect → QA-Tester → Frontend/Backend → Git-Agent
```

### The 5 Immutable Phases:

1. **Fase 0 (Story)**: Define user story with BDD in `docs/stories/*.md`
2. **Fase 1 (Spec)**: Create `openapi.yaml` contract with schemas
3. **Fase 2 (Mock)**: `chelo-harness mock` starts Prism on `:4010`
4. **Fase 3 (Test)**: `chelo-harness test` runs `*.hurl` contract tests
5. **Fase 4 (Impl)**: Backend implements on `:8000`; Frontend consumes mock on `:4010`

---

## File Structure

```
chelo-harness/
├── bin/chelo-harness           # Main Python CLI entry point (CH_VERSION, engine order, doctor)
├── lib/
│   ├── chelo_channels.py       # Slack/GitHub channel integration
│   ├── chelo_gemini_client.py  # Gemini API client for native AI
│   ├── chelo_mcp.py            # MCP integration module
│   └── ui_dashboard.py         # Terminal TUI dashboard
├── agents/
│   ├── lead-architect.md       # Meta-orchestrator prompt
│   ├── story-agent.md          # Product owner / BDD story creator
│   ├── spec-architect.md       # OpenAPI contract creator
│   ├── qa-tester.md            # Hurl test generator
│   ├── frontend-dev.md         # Frontend developer
│   ├── backend-dev.md          # Backend developer
│   └── git-agent.md            # Git release specialist
├── docs/
│   ├── 01-filosofia-spec-first.md   # Spec-First philosophy
│   ├── 02-arquitectura-y-gobernanza.md  # Governance and safety brakes
│   ├── 03-integracion-daily-board-y-agile.md  # Daily Board / Agile integration
│   ├── 04-motores-de-agentes-y-configuracion.md  # Engine order, fallback, doctor
│   └── stories/                # BDD user stories (US-* markdown)
├── tests/                      # Hurl contract tests
├── .github/workflows/
│   ├── quality-gate.yml        # CI: Prism + Hurl validation
│   └── release.yml             # Release: packages bundle on v* tags
├── openapi.yaml                # OpenAPI 3.0 specification (source of truth)
├── AGENTS.md                   # Project-specific governance rules
└── install.sh                  # One-liner installer
```

## Important Note: This Is the Tool Repository

No analizamos un repo con estos archivos porque chelo-harness es una herramienta/arnés que genera esos archivos cuando se le pide que inicialice un proyecto (`chelo-harness init`).

Es decir:
- `openapi.yaml` → se crea con init para definir el contrato API
- `docs/stories/` → se crea con init para las historias BDD
- `tests/` → se crea con init para los tests .hurl
- `AGENTS.md` → se crea con init para las reglas de gobernanza del proyecto

---

## Governance Rules (Critical)

### Quality Gate - Rule of 10 Changes
- Maximum **10 files modified** per cycle (enforced by `audit_changes_rule()`)
- More than 10 changes triggers immediate stop with "FRENO DE SEGURIDAD"
- This prevents sprawling changes and maintains atomic delivery

### Spec-First Principles
- **Single Source of Truth**: `openapi.yaml` defines all endpoints, schemas, and examples
- **Contract Before Code**: Frontend consumes `:4010` (Prism mock); Backend implements `:8000`
- **No AI Attribution**: Commits must NOT contain "Co-Authored-By" or LLM references
- **No Speculative Endpoints**: Only endpoints defined in User Stories are authorized

### Agent Scope (Constrained Prompts)
- `story-agent`: Defines `docs/stories/US-*.md` with Gherkin scenarios
- `spec-architect`: Maintains `openapi.yaml` - NO backend code
- `qa-tester`: Creates `tests/*.hurl` with `header "sl-violations" not exists`
- `frontend-dev`: Consumes `http://localhost:4010`, never touches backend
- `backend-dev`: Implements contract on `:8000`, never modifies tests
- `git-agent`: Conventional commits, no AI signatures, auto-close issues

### Agent Engine Order (Multi-Engine Fallback)
Engine priority resolution (highest first):
1. `CHELO_AGENT_ORDER` env var (e.g. `claude,agy`)
2. `~/.config/chelo-harness/config.json` (`agent_order` key; `XDG_CONFIG_HOME` respected)
3. Hard-coded default: `["agy", "opencode", "claude"]`

- First engine = **default**; remaining engines = **hot-fallback auxiliaries**.
- Non-interactive confined runs: on engine failure (missing binary, crash, non-zero exit), `run_agent_command()` retries with the next engine in the order and returns the exit code (1 if all fail).
- Interactive sessions: fall back only when the binary cannot launch (`FileNotFoundError`); a mid-conversation failure is NOT retried on another engine (avoids duplicating the prompt).
- Helpers: `get_agent_order()`, `agent_engine_exists(engine)`, `build_agent_cmd(engine, prompt, interactive)`, `find_agent_runner()`.
- `chelo-harness setup` section 5 asks for the order interactively (only among detected engines) and persists it via `save_agent_order()`.

### Versioning & Doctor
- `CH_VERSION` in `bin/chelo-harness` is the harness version (exposed via `chelo-harness --version`).
- `PINNED_VERSIONS` mirrors `install.sh` pins (Hurl 8.0.1, Prism 5.12.0, gh 2.103.0); `cmd_doctor()` compares installed vs pinned vs latest GitHub release and flags `✗` for binaries that fail to launch.
- Release tags `v*` trigger `.github/workflows/release.yml`; bump `CH_VERSION` and tag together.

---

## Development Workflow

### Initialize New Project
```bash
chelo-harness init
# Creates: docs/, tests/, openapi.yaml, AGENTS.md, .github/workflows/quality-gate.yml
```

### Daily Development Cycle
```bash
# 1. Define story (interactive or by agent)
chelo-harness agent story

# 2. Create/update OpenAPI contract
chelo-harness agent spec

# 3. Start mock server
chelo-harness mock &

# 4. Run contract tests
chelo-harness test

# 5. Implement (backend or frontend)
chelo-harness agent back    # or: chelo-harness agent front
chelo-harness agent qa      # auto-validates contract

# 6. Commit with governance
chelo-harness commit "feat: add endpoint"
```

### Run Tests
```bash
# All tests
chelo-harness test

# Single test file
hurl tests/001_crew_management.hurl

# With HTML report
hurl --test --report-html test-reports tests/*.hurl
```

---

## CI/CD Pipeline

The `quality-gate.yml` workflow runs on every push to `main`:

1. Checkout + Node.js setup
2. Install Prism CLI (`npm install -g @stoplight/prism-cli`)
3. Install Hurl (system package)
4. Start Prism Mock with `openapi.yaml` on port 4010
5. Execute all `*.hurl` tests
6. Publish summary with violation status

---

## API Keys Setup

Required for AI-powered agent modes:

```bash
chelo-harness setup
```

Keys are saved to shell profiles (`~/.zshrc`, `~/.bashrc`, `~/.profile`) and `.env`.

| Key | Purpose |
|-----|---------|
| `GEMINI_API_KEY` | Native Gemini LLM for Lead-Architect |
| `SLACK_BOT_TOKEN` | Daily Scrum channel synchronization |
| `ANTHROPIC_API_KEY` | Claude API (alternative LLM) |
| `OPENAI_API_KEY` | ChatGPT API |

Note: the Claude Code CLI engine does NOT need `ANTHROPIC_API_KEY` — it authenticates with its own session/credentials (whatever `claude` uses when run directly, including a logged-in development setup). `load_persisted_env()` also auto-loads keys from `.env` / shell profiles at startup.

---

## Key Technical Details

- **Port 4010**: Prism Mock Server (development)
- **Port 8000**: Backend real server (production proxy)
- **Tests**: Hurl files with HTTP assertions, JSONPath validation
- **Mock Engine**: Prism CLI or fallback Python `http.server` (zero-dependency)
- **History**: `.chelo_history.json` for conversational context persistence

---

## Agent Library Location

When installed via `install.sh`, agent prompts are cached at:
- `~/.local/share/chelo/agents/` (fallback: `~/.local/lib/chelo/agents`)

---

## Common Patterns

### Creating a User Story
```markdown
# US-001: Gestion de Tripulantes

## 1. Definicion Agile
- Como: Capitán de tripulacion
- Quiero: Gestionar miembros del equipo
- Para: Asignar misiones y roles

## 2. Criterios de Aceptacion
### Escenario 1: Listar tripulantes
- Given: Sistema con tripulantes registrados
- When: GET /crew
- Then: 200, lista de tripulantes

## 3. Endpoints Autorizados
- GET /crew: Listar tripulantes
- POST /crew: Crear tripulante
```

### OpenAPI Contract Pattern
```yaml
paths:
  /health:
    get:
      summary: Healthcheck
      responses:
        '200':
          content:
            application/json:
              schema:
                type: object
                properties:
                  status: {type: string, example: "ok"}
                  timestamp: {type: string, example: "2026-10-22T19:00:00Z"}
```

### Hurl Test Pattern
```hurl
# Test health endpoint
GET http://localhost:4010/health

HTTP 200
[Asserts]
header "sl-violations" not exists
jsonpath "$.status" == "ok"
```