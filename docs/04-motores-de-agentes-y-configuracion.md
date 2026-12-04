# 04. Motores de Agentes, Configuración y Diagnóstico

Chelo-Harness es agnóstico del motor de IA: orquesta **Claude Code CLI**, **Antigravity CLI (AGY)** y **OpenCode** bajo el mismo esquema de gobernanza (prompts confinados, Quality Gate, commits sin firmas de IA).

## Orden de Motores: Predefinido y Auxiliares

El primer motor del orden es el **predefinido**; los siguientes actúan como **auxiliares de fallback**.

Se configura de tres formas (de mayor a menor prioridad):

1. **Variable de entorno** (no persiste, ideal para probar en caliente):
   ```bash
   CHELO_AGENT_ORDER="claude,agy" chelo-harness agent back
   ```
2. **Configuración persistente** (`chelo-harness setup` → sección "Motores de Agentes"):
   guarda el orden en `~/.config/chelo-harness/config.json` (respeta `XDG_CONFIG_HOME`).
3. **Default histórico**: `agy → opencode → claude`.

El orden guardado siempre contiene los tres motores: los no elegidos se agregan al final como auxiliares.

## Fallback en Caliente

`run_agent_command` no se rinde con el primer motor:

- **Ejecución confinada** (`chelo-harness agent <rol>`, self-healing): si el binario falla (no arranca, explota, o sale con código no-cero), reintenta automáticamente con el siguiente motor del orden.
- **Sesiones interactivas** (Lead-Architect, Story-Agent): solo salta a un auxiliar si el binario ni siquiera pudo lanzarse; si la conversación ya empezó y el motor terminó con error, no se repite el prompt en otro motor (evita duplicar contexto).

Cada reintento avisa en pantalla: `↪ Reintentando con motor auxiliar: <nombre>`.

## Detección de Binarios

| Motor | Ubicaciones verificadas |
| :--- | :--- |
| `agy` | `PATH` y `~/.local/bin/agy` |
| `opencode` | `PATH`, `~/.opencode/bin/opencode`, `~/.local/bin/opencode` |
| `claude` | `PATH` y `~/.local/bin/claude` |

El dispatcher unificado `run_agent_command(engine, prompt, interactive)` traduce cada motor a su invocación correcta (`agy --print`, `claude -p`, `opencode run`, etc.).

> 💡 **Claude Code sin API key**: el motor `claude` ejecuta el binario de Claude Code con su propia autenticación (la sesión logueada que ya tenga la máquina, incluidos setups de desarrollo con free tier). No requiere `ANTHROPIC_API_KEY`; esa clave es solo para llamadas directas a la API de Anthropic.

## Doctor con Versiones

`chelo-harness doctor` ahora muestra:

- La **versión del propio harness** (`CH_VERSION`) y consulta si hay una release más nueva publicada en GitHub.
- La **versión instalada** de cada herramienta: hurl, gh, prism, opencode, claude, agy.
- Avisos de actualización al comparar contra las versiones fijadas en `install.sh` (Hurl 8.0.1, Prism 5.12.0, gh 2.103.0) y contra la última release de cada proyecto.
- Detección de **binarios rotos**: si la herramienta está instalada pero no arranca (p. ej. librería compartida faltante), lo reporta con `✗` y el error exacto.

Todas las consultas de red son silenciosas: sin conexión, el doctor funciona igual y solo agrega `(sin conexión para verificar actualizaciones)`.

Para saber la versión del harness sin ejecutar el diagnóstico:

```bash
chelo-harness --version
```
