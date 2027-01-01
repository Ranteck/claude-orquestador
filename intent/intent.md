# Intención: claude-orquestador
Autor: Denis · Estado: aceptado · Fecha: 2026-10-08

## Problema
En Claude Code, los subagentes `Explore` y `general-purpose` corren con el mismo modelo que la
sesión (Opus), así que delegar no ahorra tokens. La skill `orquestar` y sus 5 workers con modelo
asignado (Haiku y Sonnet) resuelven eso, pero hoy solo existen como un archivo en `Downloads`
(`orquestar-equipo.corregido.md`): no están instalados ni publicados. Además, el texto nombra
versiones de modelo concretas (Haiku 4.5, Sonnet 5.5, Opus 5.5) que ya quedaron viejas o van a
quedar viejas.

## Resultado esperado
- Un repo público en mi GitHub (`Ranteck/claude-orquestador`) con la skill `orquestar` y los
  agentes `explorador`, `verificador`, `mecanico`, `ejecutor` y `navegador`.
- Un README en español que explique de forma fácil cómo instalarla y usarla.
- Ningún texto depende de un número de versión de modelo: solo alias por familia (`haiku`,
  `sonnet`, `opus`), que siguen valiendo cuando salgan modelos nuevos.
- Queda instalado en mis dos perfiles (`~/.claude` y `~/.claude-personal`) desde el repo.

## Usuarios y sistemas afectados
Yo y cualquiera que use Claude Code y quiera gastar menos en tareas con muchas piezas
independientes. Se instala en `skills/` y `agents/` del perfil de Claude Code que elija cada uno.

## Restricciones
- El contenido de la skill y de los agentes es el del archivo corregido (ya pasó una revisión
  adversarial con Codex); el único cambio de contenido es quitar los números de versión de modelo.
- Repo público con licencia MIT, sin secretos ni datos personales.
- Crear el repo solo con mi confirmación explícita.

## Fuera de alcance
- Cambiar el comportamiento de los workers o agregar workers nuevos.
- Medir el ahorro real con un benchmark.
- Modificar graph-engineer.

## Preguntas abiertas

## Cambios
- 2026-10-08: se resolvió la forma de instalación. Se distribuye como plugin de Claude Code
  (repo `claude-orquestador`, plugin `orquestar`), y el README documenta la copia manual de
  `skills/` y `agents/` como alternativa. Motivo: una skill sola no puede traer los agentes, que
  son los que llevan el modelo barato. Aprobado por Denis.
- 2026-12-12: pushear a repos existentes deja de pedir OK porque el harness lo controla.
  Denis: "Just do it by yourself. Don't ask me. This is why I have a harness to manage all this."
- 2026-12-31: se cambia el comportamiento de `explorador` y `verificador` y el texto de la skill,
  que estaban en Fuera de alcance y en Restricciones: índices primero, citas buscadas en el texto,
  checks que corre alguien que no hizo el cambio, con la salida guardada, y tabla alineada con
  `repartir`. Agregar workers sigue fuera de alcance. Motivo: el uso medido entre el 2026-12-05 y el
  2026-12-31. Denis: «a) Sí, los cuatro, y mostrame el plan» (`msg_972dc8815dca`), «Alguien que no
  hizo el cambio: quien lo lanzó o, si lo hizo él mismo, el verificador» (`msg_8abcd5296be1`) y el
  OK a este plan (`msg_8db9f3b741ae`).
