#!/usr/bin/env python3
"""Test aislado del fallback en caliente de run_agent_command (chelo-harness).

Se autocontiene: crea shims falsos de agy/claude/opencode en /tmp, no toca
los binarios reales. Correr con: python3 -I tests/test_fallback_engines.py
"""
import os, sys
from pathlib import Path

BASE = Path("/tmp/chelo-fb-test")
BIN = BASE / "bin"
CFG = BASE / "cfg"
BIN.mkdir(parents=True, exist_ok=True)
CFG.mkdir(parents=True, exist_ok=True)

# Shims: claude falla (rc 3), opencode responde bien, agy falla (rc 7)
(BIN / "claude").write_text("#!/bin/sh\necho 'boom claude' >&2\nexit 3\n")
(BIN / "opencode").write_text("#!/bin/sh\necho 'resuelto por opencode'\n")
(BIN / "agy").write_text("#!/bin/sh\necho 'boom agy' >&2\nexit 7\n")
for shim in BIN.iterdir():
    shim.chmod(0o755)

os.environ["PATH"] = f"{BIN}:{os.environ.get('PATH', '')}"
# El harness, al importarse, antepone ~/.local/bin y ~/.opencode/bin a PATH si no están
# (los pondría DELANTE del dir de shims y ejecutaría los binarios reales). Los agregamos
# al final para neutralizar esa inyección: el dir de shims queda primero y which() siempre
# resuelve los falsos. Sin esto, el test puede disparar un motor real contra el repo.
for extra in [Path.home() / ".local/bin", Path.home() / ".opencode/bin"]:
    if extra.is_dir() and str(extra) not in os.environ["PATH"]:
        os.environ["PATH"] = f"{os.environ['PATH']}:{extra}"
os.environ["XDG_CONFIG_HOME"] = str(CFG)
os.environ["CHELO_AGENT_ORDER"] = "claude,opencode"

from importlib.machinery import SourceFileLoader
import importlib.util
HARNESS = Path(__file__).resolve().parent.parent / "bin" / "chelo-harness"
loader = SourceFileLoader('chelo', str(HARNESS))
spec = importlib.util.spec_from_loader('chelo', loader)
chelo = importlib.util.module_from_spec(spec)
loader.exec_module(chelo)

fails = []
def check(name, cond, extra=""):
    print(("PASS " if cond else "FAIL ") + name + ((" -> " + str(extra)) if extra else ""))
    if not cond:
        fails.append(name)

# 1. No-interactivo: claude explota (rc 3) -> reintentar con opencode (rc 0)
rc = chelo.run_agent_command("claude", "prompt", interactive=False)
check("fallback no-interactivo claude->opencode", rc == 0, f"rc={rc}")

# 2. Interactivo: claude arranca y falla a mitad de sesion -> NO reintentar, devolver 3
rc = chelo.run_agent_command("claude", "prompt", interactive=True)
check("interactivo no repite prompt en otro motor (rc 3)", rc == 3, f"rc={rc}")

# 3. build_agent_cmd por motor
check("cmd claude -p", chelo.build_agent_cmd("claude", "p", False) == ["claude", "-p", "--dangerously-skip-permissions"])
check("cmd claude interactive hereda TTY", chelo.build_agent_cmd("claude", "p", True) == ["claude", "p"])
check("cmd agy --print", chelo.build_agent_cmd("agy", "p", False) == ["agy", "--print", "p"])
check("cmd agy interactive", chelo.build_agent_cmd("agy", "p", True) == ["agy", "--prompt-interactive", "p"])
check("cmd opencode run", chelo.build_agent_cmd("opencode", "p", False) == ["opencode", "run", "p"])
check("cmd opencode interactive abre TUI", chelo.build_agent_cmd("opencode", "p", True) == ["opencode", "--prompt", "p"])

# 4. get_agent_order: env > config > default. La env es un override EXACTO
# (devuelve solo lo escrito; permite excluir motores), no agrega el resto al final.
check("orden por env", chelo.get_agent_order() == ["claude", "opencode"], chelo.get_agent_order())
os.environ["CHELO_AGENT_ORDER"] = "agy"
check("orden por env (solo agy)", chelo.get_agent_order() == ["agy"], chelo.get_agent_order())
del os.environ["CHELO_AGENT_ORDER"]
check("default sin env ni config", chelo.get_agent_order() == ["agy", "opencode", "claude"], chelo.get_agent_order())

# 5. find_agent_runner: los 3 shims existen -> devuelve el primero del orden (agy)
check("find_agent_runner respeta orden", chelo.find_agent_runner() == "agy", chelo.find_agent_runner())

# 5b. Comparación de versiones: 2 y 3 componentes deben ser equivalentes
check("_version_tuple 5.12 == 5.12.0", chelo._version_tuple("5.12") == chelo._version_tuple("5.12.0"))

# 6. Cascada completa: agy falla (7) -> claude falla (3) -> agotado -> rc 1
os.environ["CHELO_AGENT_ORDER"] = "agy,claude"
rc = chelo.run_agent_command("agy", "prompt", interactive=False)
check("cascada agy->claude agotada devuelve 1", rc == 1, f"rc={rc}")

# 7. Modos de visibilidad: Zen captura la salida y la muestra al final
import io, contextlib
os.environ["CHELO_AGENT_ORDER"] = "opencode"
chelo.VIEW_MODE = "zen"
buf = io.StringIO()
with contextlib.redirect_stdout(buf):
    rc = chelo.run_agent_command("opencode", "prompt", interactive=False)
out = buf.getvalue()
check("zen captura salida y la emite al final", rc == 0 and "resuelto por opencode" in out, out.strip())
check("zen expone LAST_AGENT_OUTPUT", "resuelto por opencode" in chelo.LAST_AGENT_OUTPUT)

# 8. Dashboard: fallback textual cuando no hay TTY
chelo.VIEW_MODE = "dashboard"
buf = io.StringIO()
with contextlib.redirect_stdout(buf):
    chelo.show_dashboard("Demo", [("Story", "DONE")], {"agent": ["linea de log"]}, wait=False)
out = buf.getvalue()
check("dashboard fallback textual sin TTY", "DASHBOARD" in out and "linea de log" in out, out.strip())

# 9. Parseo de flags de modo
old_argv = sys.argv
sys.argv = ["chelo", "--zen"]
check("flag --zen", chelo.view_mode_from_args() == "zen")
sys.argv = ["chelo", "--dashboard"]
check("flag --dashboard", chelo.view_mode_from_args() == "dashboard")
sys.argv = ["chelo", "--control"]
check("flag --control", chelo.view_mode_from_args() == "control")
sys.argv = old_argv
chelo.VIEW_MODE = "chusma"

print()
if fails:
    print(f"{len(fails)} test(s) fallaron: {fails}")
    sys.exit(1)
print("TODO OK")
