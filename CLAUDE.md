# Proyecto final — Arquitectura de Software (PUJ, II-2026)

Caso **WallPay** (Leeward Fintech Group, nombres enmascarados). Este repo contiene el entregable y su bitácora. **El contenido del curso no vive aquí**: se consume desde `../agente-swa/`.

## Fuentes
| Qué | Dónde | Uso |
|---|---|---|
| Rol, reglas de estilo y glosario | `01-instrucciones-proyecto.md`, `documentos/README.md` | **Léelos al empezar** y respétalos (enmascaramiento, proveedores reales, leyenda ✅/🧪) |
| Requisitos del entregable | `00-enunciado-proyecto-curso.md` | Las 8 secciones y sus cantidades mínimas |
| Documento | `documentos/01-…` a `08-…` | Un archivo por sección |
| Bitácora | `proyecto.md` | Estado por sección, revisiones y decisiones |
| **Material del curso (fuente de verdad)** | `../agente-swa/material/` (índice en `material/INDICE.md`) y guías en `../agente-swa/salidas/guias/` | Solo lectura. La tabla de qué mazo aplica a cada sección está en `/asistente-de-arquitectura` |

## Reglas
- **Verifica contra el curso antes de escribir o aprobar contenido** de `documentos/`: ejecuta `/asistente-de-arquitectura verificar <sección>` (o el paso de verificación del skill). Ningún concepto del documento (táctica, patrón, estilo, campos de ADR, escala de riesgos) debe contradecir las diapositivas.
- **Nunca escribas en `../agente-swa/`**: es un repo público de contenido del curso, que no conoce este proyecto.
- **Sin citas en el entregable:** las referencias a diapositivas, los nombres de mazos y los ejemplos del curso van solo en el chat, nunca dentro de `documentos/`.
- No modifiques `documentos/` sin pedir permiso: propone el cambio y espera confirmación.
- Si `../agente-swa/` no está (otro equipo), avísalo; no inventes contenido del curso.

## Comandos
| Comando | Para qué |
|---|---|
| `/asistente-de-arquitectura [revisar\|ayudar\|verificar\|comite\|estado] [sección]` | Verificar contra el curso, revisar con rúbrica, construir con guía, simular la sustentación |

Para estudiar (parciales, Kahoot, flashcards), abre Claude Code en `../agente-swa/`.
