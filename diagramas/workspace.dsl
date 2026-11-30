workspace "WallPay" "Arquitectura TO-BE recomendada para WallPay (Leeward Fintech Group). Sección 5 del proyecto." {

    model {

        # ---------- Personas ----------
        persona = person "Persona" "Residente de Curazao que transfiere, paga por QR, recarga, ahorra en alcancías y solicita pagos." "Persona"
        comercio = person "Negocio / comercio" "Cobra por QR y paga una comisión por transacción." "Persona"
        agente = person "Agente" "Punto físico que recarga saldo en efectivo o con tarjeta y cobra una comisión." "Persona"
        operador = person "Operador de back-office" "Personal de Leeward Fintech Group: revisa KYC, aprueba retiros, configura tenants y da soporte." "Persona"

        # ---------- Sistemas externos ----------
        cybersource = softwareSystem "CyberSource" "Pasarela de pagos con tarjeta (Visa/Mastercard, 3-D Secure) y reembolsos." "Externo"
        shufti = softwareSystem "Shufti" "Verificación de identidad (KYC): documento, selfie y background checks, vía journey web con callbacks." "Externo"
        twilio = softwareSystem "Twilio" "Envío de SMS y OTP." "Externo"
        emailProv = softwareSystem "Proveedor de email" "Envío de correos transaccionales." "Externo"
        pushProv = softwareSystem "Proveedor de push" "Envío de notificaciones push a los dispositivos." "Externo"

        # ---------- Sistema ----------
        wallpay = softwareSystem "WallPay" "Billetera digital y plataforma de pagos móviles, multi-tenant (una isla = un tenant)." {

            mobile = container "App móvil" "Transferencias P2P, pagos QR, recargas, alcancías, solicitudes de pago y KYC." "iOS / Android (tecnología por definir)" "Móvil"
            portal = container "Portal de administración" "Colas de KYC, aprobación de retiros, operaciones de billetera, RBAC, auditoría, reportes y configuración de tenants." "React Router 8" "Web"

            gateway = container "API Gateway" "Punto único de entrada: enrutamiento por prefijo, rate limiting por IP (100 solicitudes por minuto), validación local de JWT y recepción de webhooks." "Reverse proxy .NET" "Servicio"

            identity = container "Servicio de Identidad" "Autenticación, MFA/OTP, PIN, biometría, dispositivos, tokens de acceso de corta vida, step-up y protección de cuentas." ".NET 10" "Servicio"
            identityDb = container "BD de Identidad" "Credenciales, dispositivos, sesiones, auditoría de acceso (append-only), outbox e inbox." "Azure SQL Database" "BD"

            customer = container "Servicio de Clientes y Tenants" "Onboarding de personas, negocios, comercios y agentes; KYC; contactos y grupos; configuración por tenant (tarifas, límites, flags, moneda, idiomas); API de back-office." ".NET 10" "Servicio"
            customerDb = container "BD de Clientes y Tenants" "Perfiles, estados de KYC, configuración versionada por tenant, outbox e inbox." "Azure SQL Database" "BD"

            transactions = container "Servicio de Transacciones (API)" "Ruta crítica de pagos en tiempo real: P2P, QR, solicitudes de pago, recargas, retiros, alcancías, tarifas y ledger." ".NET 10" "Servicio"
            txWorker = container "Worker de Transacciones" "Trabajo diferible y de baja prioridad: pagos programados y recurrentes, conciliación y reportes, y relay del outbox." ".NET 10 (Background service)" "Worker"
            ledgerDb = container "BD del Ledger" "Ledger de doble entrada append-only, saldos, montos bloqueados, inbox de webhooks y outbox. Zona redundante, con réplica síncrona y réplica legible para reportes." "Azure SQL Database (Business Critical)" "BD"

            notifications = container "Servicio de Notificaciones" "Consume eventos y envía push, email y SMS por tenant e idioma, fuera de la transacción de negocio." ".NET 10 (Worker)" "Worker"
            notificationsDb = container "BD de Notificaciones" "Plantillas por tenant e idioma, preferencias del usuario y bitácora de entregas." "Azure SQL Database" "BD"

            bus = container "Bus de mensajes" "Eventos de integración entre servicios (topics y colas, con colas de mensajes fallidos)." "Azure Service Bus" "Cola"
        }

        # ---------- Relaciones: contexto ----------
        persona -> wallpay "Transfiere, paga, recarga y ahorra" "App móvil"
        comercio -> wallpay "Cobra por QR y concilia comisiones" "App móvil"
        agente -> wallpay "Recarga saldo y cobra comisión" "App móvil"
        operador -> wallpay "Revisa KYC, aprueba retiros y da soporte" "Portal web"
        wallpay -> cybersource "Autoriza cobros con tarjeta y reembolsa" "HTTPS"
        cybersource -> wallpay "Notifica el resultado del pago" "Webhook"
        wallpay -> shufti "Inicia la verificación de identidad" "HTTPS"
        shufti -> wallpay "Notifica el resultado del KYC" "Callback"
        wallpay -> twilio "Envía SMS y OTP" "HTTPS"
        wallpay -> emailProv "Envía correos" "HTTPS"
        wallpay -> pushProv "Envía notificaciones push" "HTTPS"

        # ---------- Relaciones: contenedores ----------
        persona -> mobile "Usa"
        comercio -> mobile "Usa"
        agente -> mobile "Usa"
        operador -> portal "Usa"

        mobile -> gateway "Solicitudes API" "JSON/HTTPS"
        portal -> gateway "Solicitudes API" "JSON/HTTPS"

        gateway -> identity "Enruta autenticación y step-up" "JSON/HTTPS"
        gateway -> customer "Enruta clientes, tenants y back-office" "JSON/HTTPS"
        gateway -> transactions "Enruta pagos y webhooks de CyberSource" "JSON/HTTPS"

        identity -> identityDb "Lee y escribe" "SQL"
        customer -> customerDb "Lee y escribe" "SQL"
        transactions -> ledgerDb "Escribe ledger y outbox en una transacción local" "SQL"
        txWorker -> ledgerDb "Procesa lotes a baja prioridad; lee reportes de la réplica legible" "SQL"
        notifications -> notificationsDb "Lee plantillas; registra entregas" "SQL"

        identity -> bus "Publica y consume eventos (outbox / inbox)" "AMQP"
        customer -> bus "Publica y consume eventos (outbox / inbox)" "AMQP"
        transactions -> bus "Consume cambios de configuración de tenants" "AMQP"
        txWorker -> bus "Publica eventos del outbox" "AMQP"
        notifications -> bus "Consume eventos (inbox idempotente)" "AMQP"

        transactions -> cybersource "Autoriza cobros y reembolsa (circuit breaker y retry)" "HTTPS"
        cybersource -> gateway "Envía webhooks de pago" "HTTPS"
        customer -> shufti "Inicia el journey de KYC" "HTTPS"
        shufti -> gateway "Envía callbacks de KYC" "HTTPS"
        identity -> twilio "Envía OTP por SMS (enrolamiento y recuperación)" "HTTPS"
        notifications -> twilio "Envía SMS" "HTTPS"
        notifications -> emailProv "Envía correos" "HTTPS"
        notifications -> pushProv "Envía push" "HTTPS"

        # ---------- Componentes: Servicio de Transacciones (API) ----------
        transactions {
            paymentsApi = component "Payments API" "Endpoints de P2P, QR, solicitudes de pago, recargas, retiros y alcancías. Valida el JWT y el step-up token." "ASP.NET Core minimal API" "Componente"
            idemFilter = component "Idempotency Filter" "Exige Idempotency-Key; si la operación ya se procesó, devuelve el resultado previo." "Middleware" "Componente"
            riskRules = component "Risk & Limits Evaluator" "Aplica límites del tenant, velocidad, monto, beneficiario nuevo y confianza del dispositivo; decide si exige step-up." "Servicio de dominio" "Componente"
            feeEngine = component "Fee Engine" "Calcula tarifas porcentuales y fijas por tipo de transacción y tenant, con topes." "Servicio de dominio" "Componente"
            tenantCache = component "Tenant Config Cache" "Réplica local y versionada de tarifas y límites; se actualiza por eventos, sin llamar a Clientes en el pago." "Caché en proceso" "Componente"
            ledgerModule = component "Ledger Module" "Asientos de doble entrada append-only, saldos y montos bloqueados; escribe el outbox en la misma transacción." "Módulo de dominio" "Componente"
            cyberAdapter = component "CyberSource Adapter" "Anti-corruption layer hacia CyberSource con timeouts, retry con backoff y circuit breaker." "Cliente HTTP" "Componente"
            webhookInbox = component "Webhook Inbox Handler" "Verifica la firma, deduplica por id de evento y aplica el efecto una sola vez." "ASP.NET Core minimal API" "Componente"
        }

        gateway -> paymentsApi "Enruta pagos" "JSON/HTTPS"
        gateway -> webhookInbox "Enruta webhooks de CyberSource" "JSON/HTTPS"
        paymentsApi -> idemFilter "Pasa por"
        paymentsApi -> riskRules "Evalúa riesgo y límites"
        paymentsApi -> feeEngine "Calcula tarifas"
        paymentsApi -> ledgerModule "Asienta el pago"
        paymentsApi -> cyberAdapter "Cobra o reembolsa con tarjeta"
        riskRules -> tenantCache "Lee límites"
        feeEngine -> tenantCache "Lee tarifas"
        tenantCache -> bus "Se suscribe a cambios de configuración" "AMQP"
        ledgerModule -> ledgerDb "Escribe asientos y outbox" "SQL"
        webhookInbox -> ledgerModule "Aplica el efecto una sola vez"
        webhookInbox -> ledgerDb "Registra el id del evento (inbox)" "SQL"
        cyberAdapter -> cybersource "Cobra y reembolsa" "HTTPS"
        cybersource -> webhookInbox "Webhook de pago" "HTTPS"

        # ---------- Componentes: Worker de Transacciones ----------
        txWorker {
            scheduler = component "Job Scheduler" "Dispara pagos programados y recurrentes; un solo líder activo mediante lease, sin cron en un nodo único." "Hosted service" "Componente"
            batchExecutor = component "Batch Executor" "Ejecuta lotes pequeños con concurrencia limitada y pausa cuando hay carga de pagos en tiempo real." "Hosted service" "Componente"
            outboxRelay = component "Outbox Relay" "Publica en el bus los eventos del outbox (al menos una vez)." "Hosted service" "Componente"
            reporting = component "Reconciliation & Reports" "Conciliación y reportes de comisiones sobre la réplica legible." "Hosted service" "Componente"
        }

        scheduler -> batchExecutor "Entrega trabajos vencidos"
        scheduler -> ledgerDb "Adquiere el lease del líder" "SQL"
        batchExecutor -> ledgerDb "Postea pagos en lotes a baja prioridad" "SQL"
        outboxRelay -> ledgerDb "Lee eventos pendientes" "SQL"
        outboxRelay -> bus "Publica eventos" "AMQP"
        reporting -> ledgerDb "Lee de la réplica legible" "SQL"

        # ---------- Componentes: Servicio de Identidad ----------
        identity {
            authApi = component "Auth API" "Login, MFA/OTP, PIN, biometría y registro de dispositivos." "ASP.NET Core minimal API" "Componente"
            tokenService = component "Token Service" "Emite JWT de 15 min y refresh tokens rotables; revoca sesiones." "Servicio de dominio" "Componente"
            deviceRegistry = component "Device Registry" "Vincula el usuario a sus dispositivos y mantiene su nivel de confianza." "Servicio de dominio" "Componente"
            stepUp = component "Step-up Challenge Service" "Reto con un segundo factor que no es SMS; emite un step-up token firmado y ligado a la operación." "Servicio de dominio" "Componente"
            accountProtection = component "Account Protection" "Bloqueo de cuentas, restricción de login y revocación de accesos." "Servicio de dominio" "Componente"
            auditWriter = component "Audit Log Writer" "Registro append-only e inmutable de accesos e intentos." "Servicio de dominio" "Componente"
            twilioAdapter = component "Twilio Adapter" "OTP por SMS para enrolamiento y recuperación, con circuit breaker." "Cliente HTTP" "Componente"
        }

        gateway -> authApi "Enruta login" "JSON/HTTPS"
        gateway -> stepUp "Enruta retos de step-up" "JSON/HTTPS"
        authApi -> tokenService "Emite tokens"
        authApi -> deviceRegistry "Valida y registra dispositivos"
        authApi -> accountProtection "Consulta bloqueos"
        authApi -> twilioAdapter "Envía OTP"
        authApi -> auditWriter "Registra intentos"
        stepUp -> deviceRegistry "Consulta confianza del dispositivo"
        stepUp -> auditWriter "Registra retos"
        tokenService -> identityDb "Guarda refresh tokens" "SQL"
        deviceRegistry -> identityDb "Lee y escribe" "SQL"
        accountProtection -> identityDb "Lee y escribe" "SQL"
        auditWriter -> identityDb "Inserta (append-only)" "SQL"
        twilioAdapter -> twilio "Envía SMS" "HTTPS"

        # ---------- Componentes: Servicio de Clientes y Tenants ----------
        customer {
            onboardingApi = component "Onboarding API" "Registro de personas, negocios, comercios y agentes." "ASP.NET Core minimal API" "Componente"
            kycManager = component "KYC Manager" "Estados del KYC, journey de Shufti y cola de revisión manual." "Servicio de dominio" "Componente"
            shuftiAdapter = component "Shufti Adapter" "Anti-corruption layer hacia Shufti con retry y circuit breaker." "Cliente HTTP" "Componente"
            kycInbox = component "KYC Webhook Inbox" "Verifica la firma, deduplica los callbacks de Shufti y aplica el resultado una sola vez." "ASP.NET Core minimal API" "Componente"
            tenantConfig = component "Tenant Configuration Module" "Tarifas, límites, feature flags, moneda e idiomas por tenant; versionado; publica eventos de cambio por outbox." "Módulo de dominio" "Componente"
            contacts = component "Contacts & Groups" "Contactos, favoritos, invitaciones y grupos de pago." "Módulo de dominio" "Componente"
            backofficeApi = component "Back-office API" "Colas de KYC, gestión de clientes y configuración de tenants, con RBAC y auditoría." "ASP.NET Core minimal API" "Componente"
        }

        gateway -> onboardingApi "Enruta onboarding" "JSON/HTTPS"
        gateway -> backofficeApi "Enruta back-office" "JSON/HTTPS"
        gateway -> kycInbox "Enruta callbacks de Shufti" "JSON/HTTPS"
        onboardingApi -> kycManager "Solicita KYC"
        onboardingApi -> contacts "Gestiona contactos"
        backofficeApi -> kycManager "Aprueba o rechaza KYC"
        backofficeApi -> tenantConfig "Configura tenants"
        kycManager -> shuftiAdapter "Inicia el journey"
        kycInbox -> kycManager "Aplica el resultado"
        shuftiAdapter -> shufti "Inicia el journey" "HTTPS"
        shufti -> kycInbox "Callback de KYC" "HTTPS"
        kycManager -> customerDb "Lee y escribe" "SQL"
        tenantConfig -> customerDb "Lee y escribe (versionado y outbox)" "SQL"
        contacts -> customerDb "Lee y escribe" "SQL"
        kycInbox -> customerDb "Registra el id del evento (inbox)" "SQL"

        # ---------- Componentes: Servicio de Notificaciones ----------
        notifications {
            eventConsumers = component "Event Consumers" "Suscripciones al bus; inbox idempotente y reintentos con cola de mensajes fallidos." "Hosted service" "Componente"
            templateRenderer = component "Template Renderer" "Resuelve plantillas por tenant e idioma, con caché de 60 s." "Servicio de dominio" "Componente"
            preferences = component "Preference Manager" "Aplica las preferencias del usuario (activado, desactivado u opt-in)." "Servicio de dominio" "Componente"
            pushAdapter = component "Push Adapter" "Envía push con retry y circuit breaker." "Cliente HTTP" "Componente"
            emailAdapter = component "Email Adapter" "Envía correos con retry y circuit breaker." "Cliente HTTP" "Componente"
            smsAdapter = component "SMS Adapter" "Envía SMS por Twilio con retry y circuit breaker." "Cliente HTTP" "Componente"
        }

        eventConsumers -> bus "Consume eventos" "AMQP"
        eventConsumers -> preferences "Filtra por preferencias"
        eventConsumers -> templateRenderer "Renderiza el mensaje"
        eventConsumers -> pushAdapter "Despacha push"
        eventConsumers -> emailAdapter "Despacha email"
        eventConsumers -> smsAdapter "Despacha SMS"
        templateRenderer -> notificationsDb "Lee plantillas" "SQL"
        preferences -> notificationsDb "Lee preferencias" "SQL"
        eventConsumers -> notificationsDb "Registra entregas e inbox" "SQL"
        pushAdapter -> pushProv "Envía push" "HTTPS"
        emailAdapter -> emailProv "Envía correos" "HTTPS"
        smsAdapter -> twilio "Envía SMS" "HTTPS"

        # ---------- Despliegue ----------
        production = deploymentEnvironment "Produccion" {

            deploymentNode "Teléfono del usuario" "iOS / Android" "" {
                containerInstance mobile
            }
            deploymentNode "Navegador del operador" "Chrome, Edge o Firefox" "" {
                containerInstance portal
            }

            azure = deploymentNode "Microsoft Azure: región primaria" "Con zonas de disponibilidad (región por definir)" "Azure" {

                aca = deploymentNode "Azure Container Apps (zone-redundant)" "Al menos 2 réplicas de cada servicio en zonas distintas" "Azure Container Apps" {
                    z1 = deploymentNode "Réplicas en zona 1" "" "" {
                        containerInstance gateway
                        containerInstance identity
                        containerInstance customer
                        containerInstance transactions
                        containerInstance txWorker
                        containerInstance notifications
                    }
                    z2 = deploymentNode "Réplicas en zona 2" "" "" {
                        containerInstance gateway
                        containerInstance identity
                        containerInstance customer
                        containerInstance transactions
                        containerInstance txWorker
                        containerInstance notifications
                    }
                }

                sqlLedger = deploymentNode "Azure SQL Database: ledger" "Business Critical, zone-redundant" "Azure SQL Database" {
                    ledgerPrimary = deploymentNode "Réplica primaria (zona 1)" "" "" {
                        containerInstance ledgerDb
                    }
                    ledgerSecondary = deploymentNode "Réplica secundaria síncrona y legible (zona 2)" "" "" {
                        containerInstance ledgerDb
                    }
                }

                sqlOthers = deploymentNode "Azure SQL Database: otros servicios" "Zone-redundant" "Azure SQL Database" {
                    containerInstance identityDb
                    containerInstance customerDb
                    containerInstance notificationsDb
                }

                sbus = deploymentNode "Azure Service Bus" "Zone-redundant (nivel por validar)" "Azure Service Bus" {
                    containerInstance bus
                }

                keyvault = infrastructureNode "Azure Key Vault" "Secretos, llaves y certificados" "Azure Key Vault"
                monitor = infrastructureNode "Azure Monitor / Application Insights" "Telemetría con OpenTelemetry: trazas, métricas y logs" "Azure Monitor"
            }

            dr = deploymentNode "Microsoft Azure: región secundaria (DR)" "Recuperación ante la caída de una región" "Azure" {
                ledgerDr = deploymentNode "Azure SQL failover group" "Réplica asíncrona del ledger" "Azure SQL Database" {
                    containerInstance ledgerDb
                }
            }

            aca -> keyvault "Lee secretos con identidad administrada"
            aca -> monitor "Envía telemetría" "OTLP"
            ledgerPrimary -> ledgerSecondary "Replicación síncrona (RPO = 0)"
            ledgerPrimary -> ledgerDr "Replicación asíncrona entre regiones"
        }
    }

    views {

        systemContext wallpay "01-contexto" "Nivel 1. Contexto de WallPay." {
            include *
            autolayout lr
        }

        container wallpay "02-contenedores" "Nivel 2. Contenedores de WallPay." {
            include *
            autolayout tb
        }

        component transactions "03-componentes-transacciones" "Nivel 3. Componentes del Servicio de Transacciones (API)." {
            include *
            autolayout tb
        }

        component txWorker "04-componentes-worker" "Nivel 3. Componentes del Worker de Transacciones." {
            include *
            autolayout lr
        }

        component identity "05-componentes-identidad" "Nivel 3. Componentes del Servicio de Identidad." {
            include *
            autolayout tb
        }

        component customer "06-componentes-clientes" "Nivel 3. Componentes del Servicio de Clientes y Tenants." {
            include *
            autolayout tb
        }

        component notifications "07-componentes-notificaciones" "Nivel 3. Componentes del Servicio de Notificaciones." {
            include *
            autolayout tb
        }

        deployment wallpay "Produccion" "08-despliegue" "Despliegue en Azure: zonas de disponibilidad y región secundaria." {
            include *
            autolayout lr
        }

        dynamic wallpay "09-dinamico-p2p-stepup" "Transferencia P2P a un beneficiario nuevo con step-up (escenario E3 y consistencia)." {
            persona -> mobile "Ordena una transferencia a un beneficiario nuevo"
            mobile -> gateway "Envía la transferencia con Idempotency-Key"
            gateway -> transactions "Valida el JWT y enruta; el riesgo exige step-up"
            mobile -> gateway "Responde el reto con un segundo factor no SMS"
            gateway -> identity "Valida el reto y emite el step-up token"
            mobile -> gateway "Reintenta con el step-up token y la misma Idempotency-Key"
            gateway -> transactions "Valida el token y el riesgo"
            transactions -> ledgerDb "Asienta ledger y outbox en una transacción local"
            txWorker -> ledgerDb "Lee el evento pendiente del outbox"
            txWorker -> bus "Publica TransferCompleted"
            notifications -> bus "Consume el evento (inbox idempotente)"
            notifications -> pushProv "Notifica al titular"
            autolayout lr
        }

        dynamic wallpay "10-dinamico-webhook" "Webhook duplicado de CyberSource procesado una sola vez (consistencia)." {
            cybersource -> gateway "Envía el webhook de pago (puede llegar dos veces)"
            gateway -> transactions "Enruta el webhook"
            transactions -> ledgerDb "Inserta el id del evento (inbox) y aplica el efecto en una transacción; si ya existe, lo ignora"
            txWorker -> ledgerDb "Lee el evento pendiente del outbox"
            txWorker -> bus "Publica PaymentConfirmed"
            notifications -> bus "Consume el evento"
            notifications -> emailProv "Envía el comprobante"
            autolayout lr
        }

        styles {
            element "Element" {
                color #ffffff
            }
            element "Persona" {
                shape Person
                background #08427b
            }
            element "Software System" {
                background #1168bd
            }
            element "Externo" {
                background #999999
            }
            element "Container" {
                background #438dd5
            }
            element "BD" {
                shape Cylinder
            }
            element "Cola" {
                shape Pipe
            }
            element "Móvil" {
                shape MobileDevicePortrait
            }
            element "Web" {
                shape WebBrowser
            }
            element "Worker" {
                background #2e6fa8
            }
            element "Component" {
                background #85bbf0
                color #000000
            }
            relationship "Relationship" {
                color #707070
                thickness 2
            }
        }
    }
}
