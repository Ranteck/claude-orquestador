#!/bin/sh
# Chequeos estáticos del plugin. Uso: sh tests/check.sh (desde cualquier directorio).
# Resultado por stdout; cada falla por stderr. Sale con 1 si algo falla.

cd "$(dirname "$0")/.." || exit 1
fails=0

fail() {
  echo "FALLA: $1" >&2
  fails=$((fails + 1))
}

frontmatter() {
  sed -n '1,/^---$/p' "$1" | sed '1d'
}

has_line() {
  frontmatter "$1" | grep -qxF "$2" || fail "$1: falta '$2' en el frontmatter"
}

lacks_key() {
  frontmatter "$1" | grep -q "^$2:" && fail "$1: no debería declarar '$2'"
}

# REQ-2: familia, esfuerzo, tope de turnos y herramientas de cada worker
check_agent() {
  file="agents/$1.md"
  if [ ! -f "$file" ]; then
    fail "falta $file"
    return
  fi
  has_line "$file" "name: $1"
  has_line "$file" "model: $2"
  has_line "$file" "maxTurns: $4"
  has_line "$file" "tools: $5"
  if [ -n "$3" ]; then has_line "$file" "effort: $3"; else lacks_key "$file" effort; fi
}

check_agent explorador haiku "" 20 "Read, Grep, Glob, Bash, WebFetch, WebSearch"
check_agent verificador haiku "" 10 "Read, Grep, Glob, Bash"
check_agent mecanico haiku "" 30 "Read, Edit, Write, Grep, Glob, Bash"
check_agent ejecutor sonnet medium 40 "Read, Edit, Write, Grep, Glob, Bash, WebFetch"
check_agent navegador sonnet medium 30 "Read, mcp__claude-in-chrome__tabs_context_mcp, mcp__claude-in-chrome__tabs_create_mcp, mcp__claude-in-chrome__tabs_close_mcp, mcp__claude-in-chrome__navigate, mcp__claude-in-chrome__computer, mcp__claude-in-chrome__read_page, mcp__claude-in-chrome__get_page_text, mcp__claude-in-chrome__find, mcp__claude-in-chrome__form_input, mcp__claude-in-chrome__javascript_tool, mcp__claude-in-chrome__read_console_messages, mcp__claude-in-chrome__read_network_requests, mcp__claude-in-chrome__resize_window, mcp__claude-in-chrome__browser_batch"

# REQ-1, REQ-3, REQ-6: la skill existe y contempla el nombre con prefijo de plugin
skill=skills/orquestar/SKILL.md
if [ -f "$skill" ]; then
  has_line "$skill" "name: orquestar"
  grep -qF 'orquestar:<worker>' "$skill" || fail "$skill: no explica el nombre con prefijo de plugin"
else
  fail "falta $skill"
fi

# Frontmatter en YAML estricto; en el monorepo también el de las otras carpetas.
if [ -f ../tests/ci.py ]; then set -- ../*/skills/*/SKILL.md; else set -- skills/*/SKILL.md; fi
python3 - "$@" <<'PY' || fail "hay frontmatter que no es YAML estricto"
import re, sys
try:
    import yaml
except ImportError:
    print("Aviso: falta PyYAML. Solo se comprueban los delimitadores y el «: » sin comillas.", file=sys.stderr)
    yaml = None
bad = False
for path in sys.argv[1:]:
    parts = open(path, encoding="utf-8").read().split("---\n", 2)
    error = None
    if len(parts) < 3 or parts[0]:
        error = "falta el frontmatter"
    elif re.search(r"""^[\w-]+: +(?![ "'|>\[{]).*:( |$)""", parts[1], re.M):
        error = "valor con «: » sin comillas"
    elif yaml:
        try:
            yaml.safe_load(parts[1])
        except yaml.YAMLError as exc:
            error = str(exc)
    if error:
        bad = True
        print(f"{path}: {error}", file=sys.stderr)
sys.exit(bad)
PY

# REQ-1: el nombre del plugin coincide entre manifiestos
for manifest in .claude-plugin/plugin.json .claude-plugin/marketplace.json; do
  grep -qF '"name": "orquestar"' "$manifest" || fail "$manifest: el plugin no se llama 'orquestar'"
done

# REQ-4: ninguna versión de modelo en lo que se distribuye. intent/ queda afuera porque
# describe el problema original citando las versiones que había.
versions=$(grep -rnEi '(haiku|sonnet|opus|fable)[ -]?[0-9]' \
  README.md skills agents .claude-plugin 2>/dev/null)
[ -n "$versions" ] && fail "versiones de modelo encontradas:
$versions"

# REQ-4, REQ-5: secciones del README en orden y enlace a los precios oficiales
if [ -f README.md ]; then
  prev=0
  for heading in "Qué resuelve" "Instalación" "Comprobar que quedó instalado" "Uso" \
    "Los workers" "Cuándo conviene delegar" "Actualizar y desinstalar" "Instalación manual"; do
    line=$(grep -nxF "## $heading" README.md | head -n 1 | cut -d: -f1)
    if [ -z "$line" ]; then
      fail "README.md: falta la sección '## $heading'"
    elif [ "$line" -le "$prev" ]; then
      fail "README.md: '## $heading' está fuera de orden"
    else
      prev=$line
    fi
  done
  grep -qF 'https://platform.claude.com/docs/en/about-claude/pricing' README.md \
    || fail "README.md: falta el enlace a los precios oficiales"
else
  fail "falta README.md"
fi

# REQ-7: licencia MIT
[ "$(head -n 1 LICENSE 2>/dev/null)" = "MIT License" ] || fail "LICENSE no es MIT"

# El bloque del registro está copiado en la skill y en el verificador: las copias son
# iguales y anotan el código de salida real del comando.
log_block() {
  awk '/^Bloque del registro:$/{s=1} s&&/^```$/{exit} f{print} s&&/^```bash$/{f=1}' "$1"
}
block=$(log_block "$skill")
[ -n "$block" ] && [ "$block" = "$(log_block agents/verificador.md)" ] \
  || fail "el bloque del registro falta o difiere entre $skill y agents/verificador.md"

# Corre el bloque con el comando $1 en el repo descartable; su registro debe decir exit=$2.
check_exit() {
  [ -n "$block" ] || return # el bloque vacío ya se reportó arriba
  got=$(cd "$tmp" && log=$(bash -c "$(printf '%s\n' "$block" | sed "s#^<comando>\$#$1#")") &&
    sed -n 's/^exit=\([0-9]*\) fin=.*/\1/p' "$log")
  [ "$got" = "$2" ] || fail "el bloque del registro anota exit=$got y no $2 con: $1"
}

# Sin las variables GIT_* de quien llama (un hook), para no anotar en el repo real.
unset $(git rev-parse --local-env-vars)
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
git init -q "$tmp" || exit 1
check_exit true 0
check_exit 'false | tail -4' 1
check_exit "sh -c 'exit 3; true'" 3
# Con el comando vacío la shell corta sin imprimir la ruta: se leen los registros de la carpeta.
rm -rf "$tmp/.git/verificaciones"
(cd "$tmp" && bash -c "$(printf '%s\n' "$block" | sed 's#^<comando>$##')") >/dev/null 2>&1
grep -qs '^exit=0' "$tmp"/.git/verificaciones/*.log \
  && fail "el bloque del registro anota exit=0 con el comando vacío"

if [ "$fails" -gt 0 ]; then
  echo "$fails chequeo(s) fallaron"
  exit 1
fi
echo "OK: todos los chequeos pasaron"
