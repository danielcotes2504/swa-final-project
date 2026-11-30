# Enunciado: Proyecto del Curso de Arquitectura de Software (PUJ)

## Descripción general
Cada estudiante elige un **caso práctico de su entorno laboral** y aplica en él los conceptos vistos en el curso de Arquitectura de Software.

- **Modalidad:** grupos de **dos personas**.
- **Cierre:** **sustentación** ante todo el grupo. Los compañeros actúan como **comité de arquitectura** y pueden hacer sugerencias y recomendaciones.
- **Caso elegido:** WallPay (ver `documentos/README.md`).

---

## Documento del proyecto (8 secciones)

### 1. Contexto del problema
Especificar el contexto del problema, los requerimientos funcionales y las estadísticas o métricas de uso relevantes para el análisis de arquitectura.

### 2. Identificación de atributos de calidad
Identificar los atributos de calidad explícitos e implícitos y seleccionar los **5 más importantes** según el criterio arquitectónico propio.

### 3. Escenarios de atributos de calidad
Seleccionar **3 atributos de calidad** y especificar sus escenarios, compuestos por:
- Estímulo
- Fuente del estímulo
- Artefacto
- Ambiente
- Respuesta
- Medida de la respuesta

### 4. Tácticas y patrones
Identificar las tácticas y patrones que habría que implementar para lograr la respuesta esperada en los escenarios del punto anterior.

### 5. Diseño de arquitectura
Diseñar la arquitectura del sistema con la técnica **ADD (Attribute-Driven Design)** y documentar:
- Drivers de arquitectura (**máximo 5**).
- Conceptos de diseño utilizados.
- Arquitectura refinada (**modelo C4**).

### 6. Decisiones de arquitectura
Documentar **al menos 5 decisiones** de arquitectura tomadas durante el diseño del punto anterior, usando registros **ADR (Architecture Decision Records)**.

### 7. Análisis de riesgos
Elaborar la **matriz de evaluación de riesgos** de la arquitectura, tomando los drivers o atributos de calidad más relevantes y los componentes críticos identificados a nivel de estructura. Plantear **acciones de mitigación** para los riesgos **medios y altos**.

### 8. Evaluación de arquitectura (presentación)
Preparar una presentación de **máximo 20 minutos** para mostrar la arquitectura al comité evaluador. Debe incluir:
- **Contexto del problema:** requerimientos y usuarios.
- **Drivers de arquitectura:** metas del negocio, atributos de calidad, escenarios de QA, restricciones y preocupaciones arquitectónicas.
- **Diseño de arquitectura:** modelo C4 hasta el nivel de **componentes**.
- **Registro de decisiones de arquitectura (ADR).**
- **Análisis de riesgo.**

---

## Avance
El alcance de cada etapa lo defino en la conversación. Cada sección tiene su archivo en `documentos/` (`01-…` a `08-…`). Las secciones 1 a 4 tienen un primer borrador; el estado de todas está en `documentos/README.md`.
