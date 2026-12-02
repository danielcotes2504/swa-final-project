# 1. Contexto del problema

> Proyecto WallPay · [Índice](README.md)

## 1.1 Descripción del negocio y problema
- **WallPay** es una **billetera digital y plataforma de pagos móviles** al estilo de **Wise o Revolut**, a escala regional.
- Se lanzó hace **un año** y hoy opera **solo en Curazao**.
- El plan de negocio es **desplegarse después en otras islas del Caribe**, cada una con su propio regulador, su moneda y su configuración.
- Cada isla opera (u operará) como un **tenant** (institución o marca blanca) con su propia configuración de tarifas, límites, contenido, plantillas de notificación y moneda.
- Idioma de operación: por ahora **solo inglés**. Se planea agregar otros idiomas de forma paulatina (p. ej., neerlandés y papiamento en Curazao, o el idioma de cada isla nueva).
- Tipos de cliente: **personas, negocios, comercios y agentes**. Los agentes son puntos físicos que recargan saldo en efectivo y cobran comisión.

**Problem statement:** WallPay opera en Curazao sobre un monolito distribuido on-premise cuyo servicio se degrada **todos los días**: las operaciones tardan o se interrumpen a mitad de camino, y empeora los días de pago (15 y 30) y en festividades. Además sufre **~6 caídas totales al día, de 20 a 30 min cada una** (2–3 h diarias, según el Product Owner), cuando falla la BD o el nodo de cron. Cuando una operación se interrumpe, el usuario no sabe si se cobró y la repite, lo que alimenta los dobles cobros. Eso erosiona la confianza de los usuarios: la base de usuarios **está disminuyendo**. Además, procesa webhooks duplicados que generan dobles cobros, y su diseño exige cambiar código por cada tenant nuevo, lo que bloquea la expansión planeada a otras islas. **La empresa no instrumenta la plataforma**: no mide latencia, disponibilidad ni tasa de errores, y los problemas se conocen por el PO, por soporte o por reclamos. La empresa tiene en curso una reescritura en .NET 10 con migración a Microsoft Azure.

## 1.2 Objetivos de negocio
Cada objetivo se traza luego hacia los atributos de calidad (sección 2) y los escenarios (sección 3).

| ID | Objetivo de negocio | Evidencia | Atributo que induce |
|---|---|---|---|
| OB1 | Recuperar la confianza del usuario eliminando las caídas recurrentes, para que no vuelva al efectivo | ~6 caídas al día de 20–30 min, según el PO; la base de usuarios está disminuyendo | Disponibilidad |
| OB2 | Atender los picos de quincena, fin de mes y festividades sin perder transacciones (son los momentos de mayor ingreso por tarifas) | En los picos se evidencia demasiada lentitud en las transferencias y recargas dentro de la app (reporte del PO) | Desempeño, escalabilidad |
| OB3 | Expandirse a nuevas islas o marcas blancas sin cambiar código (*time to market*) | Hoy solo Curazao, con expansión planeada a otras islas; "cada isla obliga a cambiar código" | Configurabilidad / extensibilidad |
| OB4 | Mantener las licencias: KYC/AML y PCI DSS | Dominio regulado | Seguridad, auditabilidad |
| OB5 | Cero dobles cobros y cero saldos descuadrados | Webhooks duplicados detectados por reclamos y en la conciliación, y posibles reintentos de usuarios tras operaciones lentas o interrumpidas (hipótesis: no se mide) | Requisito funcional del ledger (RF3), apoyado en Disponibilidad (reintentos seguros) |

## 1.3 Usuarios y stakeholders
| Stakeholder | Perfil | Interés principal (preocupación) |
|---|---|---|
| Personas (usuarios finales) | Residentes de Curazao que usan la app móvil para transferencias P2P, pagos QR, recargas, alcancías y solicitudes de pago | Pagar rápido y confiar en su saldo |
| Negocios y comercios | Negocios locales que cobran por QR y pagan una comisión por transacción | Cobrar por QR sin fallas y conciliar comisiones |
| Agentes | Puntos físicos que recargan saldo en efectivo o con tarjeta y cobran una comisión | Recargar en efectivo y cobrar su comisión |
| Operadores de back-office | Personal de Leeward Fintech Group en Curazao que usa el portal de administración | Revisar KYC, aprobar retiros y dar soporte (RBAC, auditoría) |
| Tenants (instituciones o marcas blancas por isla) | Institución o marca blanca que opera WallPay en una isla | Configurar tarifas, límites, contenido y moneda propios |
| Regulador | El banco central de Curazao y, después, el de cada isla nueva | Cumplimiento, trazabilidad y datos en jurisdicción |
| Dirección de Leeward Fintech Group | Dueña del producto y de la estrategia de expansión | Crecer a nuevas islas con costo controlado |
| Equipo de desarrollo y operaciones | Empresa de desarrollo que construye y opera la plataforma, con su ecosistema en Azure | Desplegar sin coordinar todos los servicios |

## 1.4 Requerimientos funcionales (agrupados por épica)
El backlog real tiene **22 épicas** y **~210 features/historias** (cifra redondeada).

| # | Módulo | Resumen |
|---|---|---|
| RF1 | Identidad y seguridad | Login, MFA/OTP, PIN, biometría, gestión de dispositivos y sesiones, bloqueo de cuentas |
| RF2 | Registro, onboarding y KYC | Onboarding de personas, negocios, comercios y agentes; KYC con Shufti; revisión manual en back-office |
| RF3 | Billetera y ledger | Saldo, ledger de doble entrada (vía cuenta de compensación), montos bloqueados, límites, tarifas y comisiones configurables |
| RF4 | Recarga de saldo | Con tarjeta vía CyberSource (inmediata tras autorizarse, reembolsable); por transferencia bancaria manual (pendiente hasta aprobación de un admin); por agente en efectivo o tarjeta (inmediata, con comisión) |
| RF5 | Retiros | A cuenta bancaria (monto bloqueado hasta que un admin aprueba o rechaza); reembolso a la tarjeta de origen vía CyberSource (hasta el monto restante del depósito) |
| RF6 | Pagos | P2P con PIN u OTP; QR a comercios (con comisión del comercio y quién paga la tarifa configurable); solicitudes de pago individuales y grupales; pagos programados y recurrentes |
| RF7 | Contactos y grupos | Descubrimiento, favoritos, recientes, invitaciones, grupos para pagos |
| RF8 | Alcancías de ahorro | Subcuentas propias o compartidas, contribuciones de miembros, contribuciones programadas, retiro al wallet |
| RF9 | Notificaciones | Push, email, SMS (Twilio) e in-app por evento; plantillas por tenant; preferencias del usuario (on, off u opt-in) |
| RF10 | Back-office | Portal de administración: dashboards, gestión de clientes, colas de KYC, operaciones de billetera, permisos (RBAC), logs de auditoría, soporte |
| RF11 | Reportes y conciliación | Reportes operativos y financieros, exportes, conciliación, reportes de comisiones de comercios y agentes |
| RF12 | Configuración y multi-tenant | Alta de islas o marcas blancas; tarifas, límites, feature flags, modo mantenimiento, países y categorías de negocio |
| RF13 | Integraciones | Adaptadores y callbacks de CyberSource, Shufti, Twilio, email y webhooks |
| RF14 | Futuro | Cuentas de negocio multiusuario con flujos de aprobación, checkout unificado para comercios y billers, pay-through wallet |
| RF15 | Migración de datos | Migración del legacy (Laravel) a la nueva plataforma: mapeo, validación, conciliación y cutover |

**Tipos de transacción con tarifa configurable**:

| Código | Transacción |
|---|---|
| PL | Recarga con tarjeta |
| WW | Wallet a wallet / QR |
| WD | Retiro o reembolso |
| MF | Recarga manual por banco |
| MC | Comisión de comercio |
| REQ | Solicitud de pago |
| DBT | Transferencia bancaria directa |
| SJ | Alcancía |

Las tarifas pueden ser porcentuales o fijas (y se suman), y admiten tope por comercio.

## 1.5 Restricciones

| ID | Restricción | Tipo |
|---|---|---|
| R1 | La plataforma se migra a la nube y debe ser **Microsoft Azure**: la empresa de desarrollo maneja todo su ecosistema (operación, CI/CD, monitoreo y licencias) en Azure | Técnica / organizacional |
| R1a | Los datos de pago y de KYC deben quedar en una región de Azure aceptada por el regulador de Curazao y, en la expansión, por el de cada isla nueva. | Regulatoria |
| R2 | Stack definido por la empresa: .NET 10, SQL Server, React Router 8 | Técnica |
| R3 | Proveedores fijos: CyberSource (tarjetas, 3DS), Shufti (KYC), Twilio (SMS/OTP) | Técnica / contractual |
| R4 | Migración desde el legacy en Laravel con cutover controlado (RF15) | Proyecto |
| R5 | Hoy solo inglés, pero la plataforma debe permitir agregar idiomas paulatinamente sin cambiar código; moneda por tenant | Negocio |
| R6 | Conectividad variable en el Caribe (redes móviles y enlaces de agentes y comercios con latencia alta e intermitencias): la plataforma debe tolerar red degradada. Hipótesis a confirmar con medición | Entorno |
| R7 | SLA objetivo definido por la empresa de desarrollo: **99,95% de disponibilidad mensual** del flujo de pagos (máximo ~21,6 min de caída no planificada al mes) | Organizacional |

## 1.6 Estadísticas y métricas de uso
Datos reportados por el negocio. **La empresa no instrumenta la plataforma**: lo que no se mide se declara explícitamente, porque sin línea base no se puede verificar ninguna medida de respuesta.

| Métrica | Valor |
|---|---|
| Islas (tenants) activas | 1 (Curazao); expansión planeada a otras islas del Caribe |
| Tendencia de usuarios | En descenso |
| Caídas del servicio | ~6 caídas totales al día, de 20–30 min cada una (2–3 h diarias), cuando falla la BD o el nodo de cron (reporte del PO) |
| Lentitud diaria | Las transferencias y recargas tardan o se interrumpen a mitad de la operación todos los días (reporte del PO) |
| Lentitud en picos | Se agrava los días 15 y 30 (sobre todo al mediodía) y en festividades (diciembre, Carnaval) (reporte del PO) |
| Webhooks duplicados o perdidos | Se detectan por reclamos de doble cobro y en la conciliación (callbacks de CyberSource y Shufti) (reporte del PO) |
| Backlog | 22 épicas, ~210 features/historias |
| Tipos de transacción con tarifa | 8 (PL, WW, WD, MF, MC, REQ, DBT, SJ) |
| Rate limit del gateway | 100 solicitudes por minuto por IP |
| Vida del token de acceso | 1.440 min (24 h) |
| Caché de plantillas de notificación | 60 s por tenant |
| **No se mide** | Latencia, disponibilidad, tasa de errores, latencia percibida por el cliente (separada de la del servidor), operaciones interrumpidas o en estado incierto, reintentos del cliente, volumen de transacciones al mes, pagos recurrentes por batch |
