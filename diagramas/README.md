# Diagramas C4 de WallPay (TO-BE recomendado)

- `workspace.dsl`: modelo y vistas en DSL de Structurizr (fuente de verdad). 10 vistas: contexto, contenedores, 5 de componentes, despliegue en Azure y 2 dinámicas.
- `png/`: renders. `dot/`: el DOT intermedio.
- `render.py`: renderiza el DSL a PNG con Graphviz (`python3 render.py`). Solo necesita Python 3 y `dot`; no usa Docker.

## Aviso
Los PNG los genera `render.py`, un renderizador propio que lee un subconjunto del DSL: **no es Structurizr**, así que el aspecto difiere del oficial. El DSL no se ha validado con el parser de Structurizr (no había Java 17+ disponible). Para validarlo y obtener el render oficial: `structurizr-cli validate -workspace workspace.dsl` o `structurizr-cli export -workspace workspace.dsl -format plantuml`.

Los nombres de los servicios de Azure y los niveles son una propuesta.
