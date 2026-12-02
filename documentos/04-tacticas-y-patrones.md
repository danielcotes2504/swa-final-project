# 4. Tácticas y patrones

> Proyecto WallPay · [Índice](README.md)

_Estado: borrador._

Cada escenario se cumple con pocas tácticas, nombradas según el árbol de su atributo. Para cada una se explica **qué hace**, **cómo se usa en WallPay** y **qué parte de la medida cubre**. Solo se incluyen las que responden a E1, E2 o E3.

## 4.1 E1 · Disponibilidad (falla de la BD del ledger)
La cadena a lograr es: detectar la falla (≤ 10 s), recuperarse (≤ 60 s) sin perder ni duplicar transacciones y evitar que se repita, dentro del SLA de 99,95%.

### Tácticas
| Táctica (rama) | Qué hace | Cómo se usa en WallPay | Medida que cubre |
|---|---|---|---|
| **Monitor** (detectar fallas) | Un componente vigila la salud de los demás | Azure Monitor y los sondeos de la plataforma vigilan la BD, las réplicas de los servicios y las colas, y avisan al operador | Detección ≤ 10 s |
| **Heartbeat** (detectar fallas) | El componente vigilado envía una señal periódica; si falta, se asume la falla | La BD primaria y las réplicas de cómputo reportan su salud cada pocos segundos | Detección ≤ 10 s |
| **Redundant Spare** (recuperarse) | Un duplicado toma el trabajo cuando falla el principal | Réplica síncrona del ledger en otra zona, con failover automático; dos o más réplicas de cada servicio | RTO ≤ 60 s, RPO = 0 |
| **Retry** (recuperarse) | Reintenta una operación ante una falla transitoria, con un límite | Las solicitudes en curso durante el failover se reintentan con backoff y la misma Idempotency-Key | ≤ 0,5% fallidas, 0 cobros duplicados |
| **Graceful Degradation** (recuperarse) | Mantiene las funciones críticas y sacrifica las demás | Si falla CyberSource solo se suspenden las recargas con tarjeta; notificaciones y reportes pueden esperar y los pagos siguen | SLA de 99,95% del flujo de pagos |
| **Removal from Service** (prevenir fallas) | Saca un componente de servicio antes de que cause un fallo | La réplica que no responde a los sondeos sale del balanceo y se reinicia | SLA, ≤ 0,5% fallidas |
| **Transactions** (prevenir fallas) | Agrupa cambios con propiedades ACID | El asiento del ledger y el evento a publicar se confirman juntos en una transacción local | 0 transacciones perdidas o a medias |

### Patrones
- **Redundant Spare en caliente (*hot spare*):** la réplica secundaria mantiene el mismo estado que la primaria y puede relevarla en segundos. Se prefiere a un repuesto tibio o frío porque su tiempo de recuperación no cabe en el SLA. **Costo:** es la alternativa más cara.
- **Circuit Breaker:** tras varios fallos seguidos hacia CyberSource, Shufti o Twilio, las llamadas fallan de inmediato durante un tiempo y luego se prueba de nuevo. Evita que un proveedor lento consuma los recursos de los pagos. **Costo:** hay que calibrar umbrales.
- **Transactional Outbox e Idempotency Key:** hacen seguros la táctica Transactions y los reintentos: ningún evento se pierde y repetir una solicitud no repite el cobro.

## 4.2 E2 · Desempeño (contención en la carga pico)
El problema no es el volumen (30 RPM) sino que el batch y las notificaciones compiten con los pagos. Por eso se controla la demanda y se administran los recursos, antes que añadir capacidad.

### Tácticas
| Táctica (rama) | Qué hace | Cómo se usa en WallPay | Medida que cubre |
|---|---|---|---|
| **Manage Work Requests** (controlar la demanda) | Acuerda y limita la tasa de llegada que el sistema admite | El Gateway admite hasta 100 RPM por IP; por encima, la respuesta no se garantiza | p95 y p99 estables |
| **Limit Event Response** (controlar la demanda) | Procesa los eventos hasta una tasa máxima; el resto espera | El Worker procesa los recurrentes a un ritmo máximo, no tan rápido como puede | p95 ≤ 1,5 s con el batch activo |
| **Prioritize Events** (controlar la demanda) | Atiende primero lo más importante | Primero pagos y recargas en línea; después recurrentes, notificaciones y reportes | p95/p99; diferido en ≤ 15 min |
| **Maintain Multiple Copies of Computations** (gestionar recursos) | Réplicas de un servicio reparten las solicitudes | Dos o más réplicas del servicio de Transacciones | p95/p99, 100% atendidas |
| **Maintain Multiple Copies of Data** (gestionar recursos) | Copias de datos reducen la contención | Reportes sobre la réplica legible; tarifas y límites en caché local | Pagos sin competir con reportes |
| **Schedule Resources** (gestionar recursos) | Define quién usa un recurso en disputa y cuándo | Lotes pequeños con concurrencia limitada sobre la BD, que ceden ante los pagos (prioridad fija) | p95/p99 |
| **Bound Queue Sizes** (gestionar recursos) | Limita lo que puede acumularse en cola | La cola en memoria del Worker es acotada; lo que no cabe sigue pendiente en la BD, no se descarta | 0 solicitudes perdidas, 0 caídas |

No se usa **Increase Resources** como respuesta principal: agrandar la base cuesta más y no elimina la contención.

### Patrones
- **Throttling:** un regulador en el Gateway controla el ritmo de entrada y protege a los servicios de la sobrecarga. **Costo:** si el límite está mal puesto rechaza tráfico legítimo (varios agentes detrás de una misma IP).
- **Load Balancer:** reparte las solicitudes entre las réplicas y hace invisible la caída de una. **Costo:** debe estar replicado para no ser un punto único de falla.
- **Worker con Competing Consumers:** el trabajo diferido sale de la API y varias instancias lo consumen sin bloquear el pago. **Costo:** esas tareas pueden tardar más en el pico.

## 4.3 E3 · Seguridad (toma de cuenta con ataques automatizados)
Se debe detectar el ataque (< 2 s), impedir que salga dinero, reaccionar y dejar evidencia, sin afectar a los usuarios legítimos.

### Tácticas
| Táctica (rama) | Qué hace | Cómo se usa en WallPay | Medida que cubre |
|---|---|---|---|
| **Detect Intrusion** (detectar ataques) | Compara el patrón de solicitudes con comportamientos maliciosos conocidos | Reglas sobre dispositivo nuevo, beneficiario nuevo, monto, hora y velocidad de intentos | Detección < 2 s |
| **Detect Service Denial** (detectar ataques) | Compara el tráfico entrante con perfiles de denegación de servicio | Alerta cuando las RPM por IP o totales superan el perfil normal (pico legítimo: ~30 RPM) | Pagos legítimos con p95 ≤ 1,5 s |
| **Identify Actors** (resistir) | Identifica el origen de cada entrada | Usuario, dispositivo vinculado e IP en cada solicitud | 100% de dispositivos nuevos reconocidos |
| **Authenticate Actors** (resistir) | Comprueba que el actor es quien dice ser | Step-up con un segundo factor ligado al dispositivo, no por SMS (inútil ante SIM swap) | 0 fondos sin verificación |
| **Limit Access** (resistir) | Reduce los puntos de entrada y el tráfico que pasa | Solo el Gateway es público y aplica 100 RPM por IP | ≤ 100 RPM por IP |
| **Restrict Login** (reaccionar) | Limita el acceso tras intentos fallidos repetidos | Tras 5 intentos fallidos en 1 min se restringe la cuenta, con bloqueo creciente | ≤ 5 intentos por cuenta |
| **Revoke Access** (reaccionar) | Restringe recursos sensibles ante un ataque | Retiene la transferencia y revoca las sesiones; los JWT duran 15 min | 0 fondos sin verificación |
| **Inform Actors** (reaccionar) | Avisa a quienes deben actuar | Notificación al titular y alerta a back-office | Notificación < 30 s |
| **Audit** (recuperarse) | Guarda las acciones y sus efectos para rastrear al atacante | Registro append-only de cada intento | 100% registrados |
| **Nonrepudiation** (recuperarse) | Impide negar que se envió una orden | El token de step-up va firmado y ligado a la operación | Evidencia de quién autorizó |

### Patrones
- **Security Gateway:** el API Gateway centraliza TLS, validación de entrada, validación del token, límites y registro, y es lo único expuesto. **Costo:** puede ser un punto único de falla (se replica, ver E1) y agrega latencia.
- **Step-up authentication con device binding:** solo las operaciones de riesgo piden el segundo factor, así el usuario habitual no sufre fricción. **Costo:** falsos positivos y una recuperación de cuenta más compleja.

## 4.4 Tácticas que se cruzan entre escenarios
- El **límite por IP** sirve a E2 (controla la demanda) y a E3 (frena el ataque).
- Las **réplicas** sirven a E1 (redundancia) y a E2 (reparto de carga).
- El **step-up** y la detección agregan latencia: E3 se paga en parte con el presupuesto de E2.
