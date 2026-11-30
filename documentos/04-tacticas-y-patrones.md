# 4. Tácticas y patrones

> Proyecto WallPay · [Índice](README.md)

_Estado: borrador._

| Escenario | Tácticas (Bass, Clements y Kazman) | Patrones / tecnología |
|---|---|---|
| **E1 – Disponibilidad** | *Detectar:* heartbeat, health checks, monitoreo. *Recuperar:* redundancia activa y pasiva, failover, reintento. *Prevenir:* retirar del servicio el nodo dañado, transacciones atómicas | Réplica primaria más standby síncrona; **Circuit Breaker** y **Retry con backoff** hacia CyberSource y Shufti; **Idempotency Key** en pagos y webhooks; **Transactional Outbox** e **Inbox**; comunicación **asíncrona por eventos** (Kafka o RabbitMQ), de modo que la caída de Onboarding no bloquee los pagos; scheduler en cluster con lock distribuido, fuera de la base OLTP; segundo sitio para DR; **Bulkhead** por tenant |
| **E2 – Desempeño** | *Controlar la demanda:* rate limiting, priorizar eventos. *Gestionar recursos:* concurrencia, múltiples copias de cómputo y de datos, caché, colas | Escalado horizontal sin estado detrás del API Gateway; **CQRS con persistencia políglota** (escrituras en el ledger relacional, lecturas de saldo e historial en proyecciones Redis o documentales); reportes en un almacén analítico vía **CDC**; colas con **Competing Consumers** para notificaciones y recurrentes; descomponer Transacciones en *Ledger* y *Payments/Orchestration*, coordinados con **Saga** |
| **E3 – Seguridad** | *Detectar:* intrusos y anomalías. *Resistir:* autenticar y autorizar actores, limitar la exposición, cifrar. *Reaccionar:* revocar el acceso, bloquear, notificar. *Recuperar:* auditoría | **Step-up authentication** y **device binding**; motor de reglas antifraude (velocidad, monto, dispositivo, geolocalización); tokens de 15 min con refresh rotable; **Zero Trust** y mTLS entre servicios; **gestión de secretos** (Vault o Key Vault); tokenización de tarjetas (PCI); **audit log append-only** o **Event Sourcing** del ledger; aislamiento de tenants reforzado (base dedicada para los tenants grandes) |

Patrones de apoyo para los atributos 4 y 5:
- **Consistencia:** Saga con compensación, idempotencia, Inbox/Outbox, ledger de doble entrada append-only.
- **Multi-tenant:** aislamiento por `tenant_id` más bulkhead, feature flags y configuración por tenant sin desplegar código.
