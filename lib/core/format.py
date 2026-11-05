"""
Constantes de formato y compatibilidad para la salida de Chelo-Harness.
"""

CYAN = "\033[0;36m"
GREEN = "\033[0;32m"
YELLOW = "\033[1;33m"
RED = "\033[0;31m"
BLUE = "\033[0;34m"
BOLD = "\033[1m"
NC = "\033[0m"


def smooth_print(text="", delay=0.0):
    print(text)
