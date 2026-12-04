# ui_dashboard.py — Dashboard agnóstico basado en Curses / ANSI para Chelo-Harness
import curses
import time


def _safe_add(stdscr, y, x, text, attr=0):
    """Escribe texto recortado a la pantalla sin lanzar errores de coordenadas."""
    max_y, max_x = stdscr.getmaxyx()
    if y < 0 or y >= max_y or x < 0 or x >= max_x:
        return
    text = text.replace("\n", " ")
    room = max_x - x - 1
    if room <= 0:
        return
    try:
        stdscr.addstr(y, x, text[:room], attr)
    except curses.error:
        pass


def _draw(stdscr, title, steps, logs_dict, wait_for_key):
    curses.curs_set(0)
    try:
        curses.start_color()
        curses.use_default_colors()
        curses.init_pair(1, curses.COLOR_CYAN, -1)
        curses.init_pair(2, curses.COLOR_GREEN, -1)
        curses.init_pair(3, curses.COLOR_YELLOW, -1)
        curses.init_pair(4, curses.COLOR_RED, -1)
    except curses.error:
        pass

    if wait_for_key:
        stdscr.timeout(250)

    while True:
        max_y, max_x = stdscr.getmaxyx()
        stdscr.erase()

        if max_y < 10 or max_x < 50:
            _safe_add(stdscr, 0, 0, "Terminal demasiado chica para el Dashboard TUI. Presioná 'q'.", curses.A_BOLD)
            stdscr.refresh()
            if not wait_for_key:
                return
            if stdscr.getch() in (ord("q"), 27):
                return
            continue

        # 1. Cabecera
        header = f" 🛡️  CHELO-HARNESS DASHBOARD — {title} "
        _safe_add(stdscr, 1, 2, header, curses.A_BOLD | curses.color_pair(1))

        # 2. Barra de hitos
        col_x = 2
        _safe_add(stdscr, 3, col_x, "Hitos: ", curses.A_BOLD)
        col_x += 7
        for name, status in steps:
            if status == "DONE":
                st_str, attr = f"[✓ {name}] ", curses.color_pair(2) | curses.A_BOLD
            elif status == "IN_PROGRESS":
                st_str, attr = f"[▶ {name}] ", curses.color_pair(3) | curses.A_BOLD
            else:
                st_str, attr = f"[○ {name}] ", curses.A_DIM
            if col_x + len(st_str) < max_x - 2:
                _safe_add(stdscr, 3, col_x, st_str, attr)
                col_x += len(st_str)

        # 3. Dos cajas de logs
        half_x = max_x // 2
        box_y = 5
        box_h = max_y - 7

        _safe_add(stdscr, box_y, 2, "🤖 AGENTE EN ACCIÓN (Output):", curses.A_BOLD)
        agent_logs = [l for l in logs_dict.get("agent", []) if l.strip()][-(box_h - 1):]
        for idx, line in enumerate(agent_logs):
            _safe_add(stdscr, box_y + 1 + idx, 2, line, curses.color_pair(0))

        _safe_add(stdscr, box_y, half_x + 1, "🧪 QA / TESTS & PRISM MOCK:", curses.A_BOLD)
        qa_logs = [l for l in logs_dict.get("qa", []) if l.strip()][-(box_h - 1):]
        for idx, line in enumerate(qa_logs):
            _safe_add(stdscr, box_y + 1 + idx, half_x + 1, line, curses.color_pair(0))

        footer = "Presioná 'q' para continuar..." if wait_for_key else "Vista previa del dashboard"
        _safe_add(stdscr, max_y - 1, 2, footer, curses.A_DIM)
        stdscr.refresh()

        if not wait_for_key:
            return

        ch = stdscr.getch()
        if ch in (ord("q"), 27):
            return
        time.sleep(0.05)


def run_curses_dashboard(title, steps, logs_dict, wait_for_key=True):
    """
    Renderiza un dashboard agnóstico en pantalla completa usando Curses nativo.
    - steps: lista de tuplas (nombre, estado: 'DONE', 'IN_PROGRESS', 'PENDING')
    - logs_dict: dict con claves como 'agent' y 'qa'; cada valor es una lista de líneas.
    - wait_for_key: si es True, espera 'q'/Esc antes de devolver el control.
    """
    curses.wrapper(_draw, title, steps, logs_dict, wait_for_key)
