# 🛡️ Chelo-Harness (Pure MCP Server)

> **Servidor MCP nativo con Gobernanza, Metodología Spec-First (OpenAPI + Prism + Hurl), Sincronización Daily Scrum y Gestión Ágil con Daily Board.**  
> *Inspirado en la ingeniería de software de la cátedra de Spec-First (ISFDyT 166) y la filosofía de arneses de software.*

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Protocol: MCP](https://img.shields.io/badge/Protocol-MCP%202024--11--05-orange.svg)](https://modelcontextprotocol.io)

---

## 🧠 ¿Por qué Chelo MCP?

Dejar que una IA escriba código libremente en un repositorio genera deuda técnica, rotura de contratos y alucinaciones. **Chelo-Harness actúa como un servidor MCP que doma al modelo imponiendo una cerca de contención (Bounded Context) mediante herramientas nativas**:

```mermaid
flowchart LR
    User["👨‍💻 Desarrollador"] --> Agent["🧠 Agente LLM (Antigravity / Claude / OpenCode)"]
    Agent <--"stdio JSON-RPC"--> Chelo["🛡️ Chelo MCP Server"]
    Chelo --> OS["💻 Sistema Operativo (Prism / Hurl / Git / Slack)"]
```

Chelo no consume tokens propios ni ejecuta clientes LLM internos: **es un ejecutor 100% determinístico y local** que le otorga al agente anfitrión las herramientas para validar contratos, ejecutar mocks, auditar cambios y sincronizar el tablero ágil.

---

## ⚡ Conexión a Clientes MCP

### En OpenCode (`~/.config/opencode/opencode.json`):
```json
{
  "mcp": {
    "chelo": {
      "type": "local",
      "enabled": true,
      "command": ["python3", "/ruta/a/chelo-harness/lib/chelo_mcp.py"]
    }
  }
}
```

### En Claude Desktop (`~/.config/Claude/claude_desktop_config.json`):
```json
{
  "mcpServers": {
    "chelo": {
      "command": "python3",
      "args": ["/ruta/a/chelo-harness/lib/chelo_mcp.py"]
    }
  }
}
```

### En Antigravity / Gemini CLI:
Registrar `chelo` apuntando a `python3 /ruta/a/chelo-harness/lib/chelo_mcp.py`.

---

## 🔌 Catálogo de Herramientas MCP (16 Tools)

Todas las herramientas soportan el parámetro opcional `workspace` para operar sobre cualquier repositorio sin cambiar el directorio de trabajo del servidor.

### 1. Gobernanza y Disyuntor
| Herramienta | Descripción |
| :--- | :--- |
| `chelo_status` | Estado integral del workspace: Git, archivos modificados vs límite de 10, OpenAPI, tests Hurl, estado del mock y stack detectado. |
| `chelo_audit_changes` | **Disyuntor de seguridad:** cuenta los archivos modificados y frena si se supera el límite de 10 cambios por ciclo. |
| `chelo_quality_gate` | Quality Gate completo: límite de 10 archivos respetado + tests de contrato en verde. |
| `chelo_commit` | Realiza commits con gobernanza: valida formato Conventional Commits y rechaza firmas artificiales de IA. |

### 2. Contrato OpenAPI y Mocks
| Herramienta | Descripción |
| :--- | :--- |
| `chelo_spec_read` | Lee y audita el contrato `openapi.yaml`: endpoints, métodos y contenido completo opcional. |
| `chelo_contract_test` | Ejecuta la batería de pruebas Hurl (`*.hurl`) contra el contrato. Levanta el mock automáticamente si no está corriendo. |
| `chelo_mock_start` | Levanta el servidor mock en segundo plano (Prism en `:4010` o fallback nativo en Python). |
| `chelo_mock_status` | Informa si el mock responde en el puerto, motor activo y PID. |
| `chelo_mock_stop` | Detiene el servidor mock activo y limpia el estado del proceso. |

### 3. Entorno y Tablero Ágil
| Herramienta | Descripción |
| :--- | :--- |
| `chelo_stack` | Detecta el stack del proyecto (backend, frontend, gestor de paquetes) y herramientas disponibles (`hurl`, `prism`, `gh`, `opencode`). |
| `chelo_doctor` | Diagnóstico del entorno: binarios instalados y estado de variables de entorno configuradas. |
| `chelo_init` | Inicializa la metodología Spec-First en el workspace (`openapi.yaml` base, `AGENTS.md` y test Hurl de salud). |
| `chelo_board_init` | Inyecta el workflow de Daily Board (GitHub Pages) en el repositorio y activa Pages. |
| `chelo_board_url` | Resuelve la URL pública del Daily Board a partir del remoto `origin`. |
| `chelo_sync` | Daily Scrum: recupera los últimos mensajes de Slack y el milestone activo con issues abiertos de GitHub. |
| `chelo_slack_post` | Publica actualizaciones de avance o alertas en el canal de Slack configurado. |

---

## 🛠️ Requisitos del Sistema

- **Python 3.10+** (utiliza únicamente la librería estándar, cero dependencias `pip`).
- **Prism CLI** (recomendado para mocks OpenAPI): `npm install -g @stoplight/prism-cli`
- **Hurl** (recomendado para pruebas de contrato): `yay -S hurl` o desde [hurl.dev](https://hurl.dev)
- **GitHub CLI** (opcional para tableros y milestones): `gh auth login`

---

## 🧪 Verificación y Tests

Para ejecutar la suite completa de tests unitarios:

```bash
python3 -m unittest discover tests
```

---

## 📄 Licencia

Copyright (c) 2026 **Juan Marcelo Rodríguez** ([@jmrodev](https://github.com/jmrodev)). Distribuido bajo Licencia MIT.
