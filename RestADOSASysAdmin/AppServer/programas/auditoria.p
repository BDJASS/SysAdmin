/*------------------------------------------------------------------------
   File        : auditoria.p
   Purpose     : Procedure generico para registrar operaciones de auditoria
   Description : Include o RUN para registrar acciones de usuarios
   Author      : sis10
   Created     : 2024-02-07
   Modified    : 2024-02-09 - Ajustado a estructura tabla AuditLog
                 2026-03-19 - Fix race condition Id-Log: EXCLUSIVE-LOCK
                              NO-WAIT + buffer separado + reintentos.

   Sintaxis de uso:

   RUN programas/auditoria.p (
       INPUT "sis10",                    /* pIdUser     */
       INPUT "TESORER",                  /* pArea       (max  8 chars) */
       INPUT "Cancel Acuses",            /* pModulo     (max 15 chars) */
       INPUT "teserp008",                /* pPrograma   (max 10 chars) */
       INPUT "CANCEL",                   /* pOperacion  (max  8 chars) */
       INPUT "Motivo: Error en pago",    /* pRespuesta  (max 30 chars) */
       INPUT "A12345",                   /* pResource   (max 30 chars) */
       INPUT NO                          /* pIdError                   */
   ).
  ----------------------------------------------------------------------*/

DEFINE INPUT PARAMETER pIdUser    AS CHARACTER NO-UNDO.
DEFINE INPUT PARAMETER pArea      AS CHARACTER NO-UNDO.
DEFINE INPUT PARAMETER pModulo    AS CHARACTER NO-UNDO.
DEFINE INPUT PARAMETER pPrograma  AS CHARACTER NO-UNDO.
DEFINE INPUT PARAMETER pOperacion AS CHARACTER NO-UNDO.
DEFINE INPUT PARAMETER pRespuesta AS CHARACTER NO-UNDO.
DEFINE INPUT PARAMETER pResource  AS CHARACTER NO-UNDO.
DEFINE INPUT PARAMETER pIdError   AS LOGICAL   NO-UNDO.

DEFINE VARIABLE vNombreUser AS CHARACTER NO-UNDO.
DEFINE VARIABLE vIdLog      AS INTEGER   NO-UNDO.
DEFINE VARIABLE iRetry      AS INTEGER   NO-UNDO.
DEFINE VARIABLE lCreated    AS LOGICAL   NO-UNDO.

/* Buffer separado para leer el ultimo Id-Log sin pisar el buffer
   que usara el CREATE AuditLog mas adelante */
DEFINE BUFFER bLastLog FOR AuditLog.

/* ── Normalizar nulos ───────────────────────────────────────────────── */
IF pIdUser    = ? THEN pIdUser    = "".
IF pArea      = ? THEN pArea      = "".
IF pModulo    = ? THEN pModulo    = "".
IF pPrograma  = ? THEN pPrograma  = "".
IF pOperacion = ? THEN pOperacion = "GET".
IF pRespuesta = ? THEN pRespuesta = "".
IF pResource  = ? THEN pResource  = "".
IF pIdError   = ? THEN pIdError   = NO.

/* ── Nombre del usuario ─────────────────────────────────────────────── */
FIND Usuario WHERE Usuario.Id-User = pIdUser NO-LOCK NO-ERROR.
IF AVAILABLE Usuario THEN
    vNombreUser = SUBSTRING(Usuario.Nom-Usuario, 1, 30).
ELSE DO:
    FIND Empleado WHERE Empleado.Iniciales = pIdUser NO-LOCK NO-ERROR.
    IF AVAILABLE Empleado THEN
        vNombreUser = SUBSTRING(Empleado.Nombre, 1, 30).
    ELSE
        vNombreUser = pIdUser.
END.

/* ── Generacion de Id-Log sin race condition ────────────────────────────
   Problema anterior: FIND LAST NO-LOCK fuera de la transaccion permitia
   que dos agentes PASOE leyeran el mismo Id-Log simultaneamente, uno de
   los dos CREATE fallaba en silencio (ON ERROR UNDO, LEAVE) y se perdia
   el registro de auditoria.

   Solucion: el FIND LAST con EXCLUSIVE-LOCK y NO-WAIT se hace DENTRO
   del mismo TRANSACTION donde se crea el registro.

   - EXCLUSIVE-LOCK sobre bLastLog impide que otro agente lea el mismo
     consecutivo mientras esta transaccion esta abierta.
   - NO-WAIT evita bloquear el agente: si otro agente ya tiene el lock,
     salimos con UNDO, LEAVE y reintentamos.
   - El lock sobre bLastLog se libera automaticamente cuando el
     TRANSACTION confirma (END), justo despues de crear el nuevo registro.
   - En produccion PASOE, con transacciones de milisegundos, 1-2
     reintentos son suficientes para todos los agentes concurrentes.
   ────────────────────────────────────────────────────────────────────── */

ASSIGN iRetry   = 0
       lCreated = FALSE.   

DO WHILE NOT lCreated AND iRetry < 5:

    iRetry = iRetry + 1.

    DO TRANSACTION ON ERROR UNDO, LEAVE:

        /* Bloquear el ultimo registro: ningun otro agente puede leer
           el mismo Id-Log hasta que esta transaccion confirme */
        FIND LAST bLastLog USE-INDEX IdxPrimary EXCLUSIVE-LOCK NO-WAIT NO-ERROR.

        /* Otro agente tiene el lock -> salir sin bloquear y reintentar */
        IF LOCKED bLastLog THEN UNDO, LEAVE.

        vIdLog = IF AVAILABLE bLastLog THEN bLastLog.Id-Log + 1 ELSE 1.

        /* El lock de bLastLog se mantiene activo hasta el END.
           Cualquier otro agente que intente FIND LAST vera LOCKED = TRUE
           y reintentara, garantizando que no haya duplicados. */
        CREATE AuditLog.
        ASSIGN
            AuditLog.Id-Log      = vIdLog
            AuditLog.Id-User     = CAPS(pIdUser)
            AuditLog.Nom-Usuario = vNombreUser
            AuditLog.Fecha       = TODAY
            AuditLog.Hora        = TIME
            AuditLog.Area        = pArea
            AuditLog.Modulo      = pModulo
            AuditLog.Programa    = pPrograma
            AuditLog.Operacion   = pOperacion
            AuditLog.IdError     = pIdError
            AuditLog.Respuesta   = pRespuesta
            AuditLog.Resource    = pResource.

        RELEASE AuditLog.

        lCreated = TRUE.

    END. /* TRANSACTION: confirma y libera el lock de bLastLog */

END. /* DO WHILE reintentos */

RELEASE bLastLog NO-ERROR.  

RETURN.   
