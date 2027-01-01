---
name: orquestar
description: 'Trabajar en modo orquestador — la sesión principal (Opus) planifica y decide, y reparte la lectura, búsqueda, ejecución y verificación en subagentes baratos (Haiku/Sonnet: explorador, verificador, mecanico, ejecutor, navegador); después revisa y sintetiza. Usar cuando el usuario diga "orquestá esto", "usá subagentes", "modo orquestador", "que lo hagan agentes más baratos", "ahorrá tokens" o "que rinda el límite", o ante tareas con muchas piezas independientes (varios archivos o módulos, un lote de tickets, auditorías, búsquedas amplias).'
---

# Orquestar con subagentes baratos

Vos (la sesión principal, el modelo caro) pensás y decidís; los workers baratos leen, buscan, ejecutan y reportan. El ahorro sale de dos lados: el modelo caro **no lee en crudo** lo que puede resumir uno barato, y el trabajo mecánico corre en Haiku/Sonnet (por token de input/output, Haiku es la familia más barata, Sonnet la intermedia y Opus la más cara; en lectura de caché la diferencia es menor). Las cifras cambian con cada modelo: ver los [precios oficiales](https://platform.claude.com/docs/en/about-claude/pricing).

Ojo: sin esta skill, los subagentes **no son baratos**. `Explore` y `general-purpose` heredan el modelo de la sesión (Opus). Por eso hay que usar los workers de abajo, que tienen su modelo asignado (alias por familia: `haiku`, `sonnet`).

## 0. Primero: ¿conviene delegar?

Delegar tiene costo fijo: brief, arranque del subagente sin caché compartida, reporte y revisión. Solo paga cuando hay **volumen para repartir**. Anthropic midió ([fuente](https://platform.claude.com/docs/en/about-claude/models/optimizing-for-cost-and-intelligence), leída el 2026-12-31) que repartir convino solo en dos casos: trabajo que no entra en una ventana de contexto y trabajo rutinario en el que unos pocos casos concentran el costo. En una cadena dependiente, o en algo que entra en un solo contexto, convino el modelo caro solo con menos esfuerzo. En su prueba de búsqueda de defectos, con subagentes Sonnet el puntaje quedó casi igual y con Haiku bajó: por eso la verificación (§5) no es opcional.

Delegá si se cumple al menos una:
- ≥3 piezas independientes (archivos, módulos, búsquedas, tickets, páginas).
- Lectura o búsqueda voluminosa de la que solo necesitás la conclusión, no el detalle.
- Trabajo mecánico bien especificado (renombres, cambios repetitivos, resumir logs de tests o build).

Hacelo vos directamente si:
- Es una sola cadena donde cada paso depende del anterior (debug fino, diseño).
- Son <3 archivos o poco trabajo.
- Necesitás el contexto intermedio para juzgar bien (ej. un diff sutil).
- Ya tenés en contexto lo que habría que leer.

Si no delegás, decilo en una línea ("lo hago directo: es una cadena dependiente") y seguí.

## 1. Planificar (vos)

Partí la tarea en unidades. Cada una lleva: objetivo, entradas (archivos/URLs), restricciones, criterio de "terminado" y formato de salida. Marcá dependencias (también de interfaz o contrato, no solo de archivo); lo que no dependa de nada va en paralelo.

## 2. Rutear al worker más barato que lo resuelve

| Unidad | `subagent_type` | Modelo |
|---|---|---|
| Buscar/ubicar código, leer y resumir archivos, docs o páginas, inventarios | `explorador` | Haiku |
| Correr tests/lint/typecheck/build de un cambio que hiciste vos; resumir logs largos | `verificador` | Haiku |
| Cambios mecánicos exactos (renombres, reemplazos, boilerplate, textos) | `mecanico` | Haiku |
| Implementar un cambio acotado con spec clara, escribir tests, borradores de docs | `ejecutor` | Sonnet, effort medium |
| Leer o preparar cosas en el navegador (backoffices, deploys, formularios) | `navegador` | Sonnet, effort medium |
| Arquitectura, debug ambiguo, decisiones de producto, revisión de cambios riesgosos, síntesis | **vos** | Opus |

- Nombres: si los workers se instalaron como plugin, se llaman `<plugin>:<worker>`: `orquestar:<worker>` desde `claude-orquestador` o `project-supervisor:<worker>` desde `project-supervisor` (ej. `orquestar:explorador` o `project-supervisor:explorador`). Si se copiaron a mano, `<worker>` a secas. Usá el nombre exacto que figure en tu lista de agentes.
- Haiku para ubicar, listar, aplicar cambios exactos y correr comandos; Sonnet (`model: "sonnet"`) cuando un dato faltante o mal resumido cambia una decisión. Anthropic midió en Haiku más omisiones importantes y más contenido inventado que en Sonnet.
- Si el proyecto usa la skill `repartir`, la implementación y las revisiones salen por ahí, y `ejecutor` queda para cuando `repartir` lo indique. Sin `repartir`, vale la tabla.
- Si no existe el worker que necesitás, **no lo reemplaces con `general-purpose`**: tiene todas las herramientas y no respeta las restricciones del worker que falta. Hacelo vos o avisale al usuario.
- No uses `Explore` para ahorrar: corre en el modelo de la sesión.
- Para escalar sin cambiar de worker, pasá `model` en la invocación: pisa al del agente (ej. `mecanico` con `model: "sonnet"`).
- Navegador: uno a la vez (comparten el mismo browser).
- Con graph-engineer: durante un ciclo graph-engineer, Codex sigue siendo el que escribe. Estos workers solo leen, buscan y verifican; `ejecutor` y `mecanico` se usan solo si elegiste explícitamente que escriba Claude.

## 3. Escribir el brief (lo más importante)

El worker arranca **sin tu contexto**: no vio la conversación. Un brief flojo = trabajo repetido. Plantilla:

```
Objetivo: <una oración: qué y para qué>
Contexto mínimo: <repo/ruta, decisiones ya tomadas, lo que NO hay que tocar>
Entradas: <archivos, rutas, funciones, URLs exactas que ya conocés>
Lectura (workers con Bash): con graphify-out/graph.json, consultá graphify para documentos; con .codegraph/, CodeGraph para código, antes de leer en crudo. Si falta el índice o falla, leé directo.
Citas (workers con Bash): si una fuente dice o no una frase o una cifra se comprueba buscándola en el texto (`grep`; una página, bajada con `curl`), no en un resumen.
Hacé: <pasos concretos>
No hagas: <commits, push, deploy, borrar, tocar otros módulos, instalar paquetes, enviar/guardar formularios>
Si una prueba que ya existía contradice este brief: frená y reportalo citando las dos cosas, sin cambiarla.
Terminado cuando: <criterio verificable: test X pasa, build ok, lista completa>
Devolvé (máx. 15 líneas, sin contar las citas archivo:línea): qué hiciste · archivos tocados · verificación y resultado · dudas o bloqueos.
```

Pasale lo que ya sabés (rutas exactas, nombres) para que no lo vuelva a buscar. Si una acción irreversible (guardar, enviar, publicar) está aprobada por el usuario en el chat, decilo explícitamente en el brief, nombrando acción, sitio y contenido exactos; si no, el worker se frena antes y reporta.

## 4. Despachar

- Unidades independientes: **todas en un mismo mensaje** (varias llamadas a Agent) para que corran en paralelo, en background.
- Si dos workers editan en paralelo archivos que se pisan, **o archivos distintos que dependen del mismo contrato** (una API y quien la usa, un esquema y sus consumidores), usá `isolation: "worktree"` o serializalos.
- Mientras corren, no dupliques su trabajo ni releas lo mismo: esperá la notificación.
- Lote muy grande (10+ unidades): proponé al usuario correrlo como workflow. No lo lances sin que lo pida.

## 5. Verificar barato y escalar

- Leé vos el diff completo, con los archivos nuevos que muestre `git status --porcelain`.
- La diferencia de las pruebas existentes que cambiaron se lee siempre, estén o no declaradas en el plan, aunque el cambio sea chico.
- Antes de decidir o editar en base a un resumen, comprobá vos las citas `archivo:línea` de las que depende esa decisión (solo esas, no el archivo entero).
- Los checks los corre alguien que no hizo el cambio: si lo hizo un worker, vos; si hiciste vos una parte, el `verificador`, con la suite completa y todas las fallas en el brief. El worker corre sus pruebas igual, pero su "tests OK" no cuenta como verificación. Si hubo workers en paralelo, corrélos una vez más sobre el resultado integrado, con la misma regla.
- Si falla: 1 reintento con el brief corregido (qué salió mal + pista concreta), subiendo un escalón (Haiku → Sonnet → Opus vía `model`). Si vuelve a fallar, lo hacés vos, salvo los checks de un cambio tuyo: avisale al usuario.
- Un "listo" sin evidencia (test que pasa, build ok, captura) no cuenta. La de los checks es el registro que escribe el shell con el bloque de abajo, también cuando los corrés vos: un solo check por registro, sin `;`, `&&`, `||` ni `&` fuera de comillas, y en la carpeta que tiene el cambio (`cd` antes del bloque; al `verificador`, pasale la ruta en el brief). Leé su comienzo y su final (`head` y `tail`) y comprobá `carpeta=`, `commit=`, `sin_commitear=`, el comando, `exit=` y los tests pasados, fallados y saltados. Si el registro falta, está cortado, no coincide con el informe o el cambio se editó después, se corren otra vez.

Bloque del registro:

```bash
cmd=$(cat <<'FIN'
<comando>
FIN
)
d=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)/verificaciones; mkdir -p "$d" 2>/dev/null && [ -w "$d" ] || d=$(mktemp -d)
log=$(mktemp "$d/$(date +%Y%m%d-%H%M%S)-XXXX.log"); { echo "inicio=$(date -Is) sesion=$CLAUDE_CODE_SESSION_ID carpeta=$PWD commit=$(git rev-parse --verify HEAD 2>/dev/null || echo ninguno) sin_commitear=$(git status --porcelain 2>/dev/null | wc -l)"; printf '$ %s\n' "$cmd"; bash -e -o pipefail -c "${cmd:?vacío}"; printf '\nexit=%s fin=%s\n' "$?" "$(date -Is)"; } >"$log" 2>&1; echo "$log"
```

## 6. Cerrar

Síntesis corta para el usuario: qué se hizo, cómo se verificó y qué quedó pendiente. Una línea con el reparto (ej. "3 unidades a Haiku, 1 a Sonnet, revisión mía").

## Anti-patrones

- Delegar una tarea chica "por las dudas": pagás el costo fijo sin volumen.
- Pedirle al worker que "investigue y decida": las decisiones son tuyas; el worker ejecuta o informa.
- Releer enteros los archivos que ya resumió el explorador (comprobar las citas de las que depende una decisión sí va; ver §5).
- Aceptar reportes con archivos enteros o logs completos: pedí siempre el resumen acotado.
- Workers que coordinan entre ellos: la coordinación pasa por vos.
