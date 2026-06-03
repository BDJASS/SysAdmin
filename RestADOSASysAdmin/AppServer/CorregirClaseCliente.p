@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").
/*------------------------------------------------------------------------
    File        : CorregirClaseCliente.p
    Purpose     : Detectar y corregir clientes sin Id-ClaseCte.
                  Paso 1 — Asignar Responsable si no lo tiene (por ciudad/giro).
                  Paso 2 — Asignar ClaseCte según Responsable resultante.

    Reglas Responsable (cuando Id-Resp = 0):
      Sin ciudad             → Resp 1  (caso base, sin mapeo de clase)
      Giro 45 (Contado)      → Resp 30 → Clase 3
      Estado "019" + Zona 1  → Resp 33 → Clase 1
      Cualquier otro foráneo → Resp 9  → Clase 2

    Reglas Clase (por Responsable):
      Resp  9 → Clase 2
      Resp 33 → Clase 1
      Resp 30 → Clase 3

    Author(s)   : sis10
    Created     : 2026-05-29
  ----------------------------------------------------------------------*/

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* =====================================================================
   Tabla de detalle: un registro por cliente afectado
   ===================================================================== */
DEFINE TEMP-TABLE ttDetalle NO-UNDO
    FIELD NumCliente    AS INTEGER
    FIELD NombreCliente AS CHARACTER FORMAT "X(50)"
    FIELD RespAnterior  AS INTEGER
    FIELD RespNuevo     AS INTEGER
    FIELD ClaseAnterior AS INTEGER
    FIELD ClaseNueva    AS INTEGER
    FIELD Motivo        AS CHARACTER FORMAT "X(80)"
    INDEX idx-num NumCliente ASCENDING.

/* =====================================================================
   Tabla de resumen: contadores globales del proceso
   ===================================================================== */
DEFINE TEMP-TABLE ttResumen NO-UNDO
    FIELD Descripcion AS CHARACTER FORMAT "X(60)"
    FIELD Cantidad    AS INTEGER
    INDEX idx-desc Descripcion ASCENDING.

/* Recolectar IDs primero (NO-LOCK) para no tener un EXCLUSIVE-LOCK largo */
DEFINE TEMP-TABLE ttPendientes NO-UNDO
    FIELD IdCliente AS INTEGER  
    INDEX idx-id IdCliente ASCENDING.
        
/* Variables auxiliares */
DEFINE VARIABLE l-Responsable AS INTEGER   NO-UNDO.
DEFINE VARIABLE l-Clase       AS INTEGER   NO-UNDO.
DEFINE VARIABLE iSinResp       AS INTEGER   NO-UNDO.
DEFINE VARIABLE iConResp       AS INTEGER   NO-UNDO.
DEFINE VARIABLE iActualizados  AS INTEGER   NO-UNDO.
DEFINE VARIABLE iRespAsignados AS INTEGER   NO-UNDO.
DEFINE VARIABLE iSinMapeo      AS INTEGER   NO-UNDO.
DEFINE VARIABLE iBloqueados    AS INTEGER   NO-UNDO.
DEFINE VARIABLE cMotivo        AS CHARACTER NO-UNDO.


/* =====================================================================
   Bloque interno: determina Responsable y Clase para un cliente dado.
   Recibe los campos necesarios por valor para no acoplar al buffer.
   ===================================================================== */
PROCEDURE DeterminarRespClase:
    DEFINE INPUT  PARAMETER pIdResp    AS INTEGER   NO-UNDO.
    DEFINE INPUT  PARAMETER pIdCiudad  AS INTEGER   NO-UNDO.
    DEFINE INPUT  PARAMETER pIdGiro    AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER pResp      AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER pClase     AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER pMotivo    AS CHARACTER NO-UNDO.

    ASSIGN 
        pResp   = pIdResp 
        pClase  = 0 
        pMotivo = "".

    /* ---- Paso 1: Responsable ---------------------------------------- */
    IF pResp = 0 OR pResp = ? THEN
    DO:   
        ASSIGN 
            pResp = 33.  /* default sin ciudad */

        IF pIdCiudad > 0 THEN
        DO:
            FIND Ciudad WHERE Ciudad.Id-Ciudad = pIdCiudad NO-LOCK NO-ERROR.
            IF AVAILABLE Ciudad THEN
            DO:
                IF pIdGiro = 45 THEN                                      /* Contado */
                    ASSIGN pResp = 30.
                ELSE
                DO:
                    IF Ciudad.Id-Estado = "019" AND Ciudad.CveZona = 1 THEN
                        ASSIGN pResp = 33.                                /* Local */
                    ELSE
                        ASSIGN pResp = 9.                                 /* Foráneo */
                END.
                ASSIGN 
                    pMotivo = "Resp derivado de ciudad " + STRING(pIdCiudad).
            END.
            ELSE
                ASSIGN pMotivo = "Ciudad " + STRING(pIdCiudad) + " no encontrada → Resp 1".
        END.
        ELSE
            ASSIGN pMotivo = "Sin ciudad → Resp 33 (sin clase asignable)".
    END.
    ELSE
        ASSIGN pMotivo = "Ya tenía Resp " + STRING(pResp).

    /* ---- Paso 2: Clase ---------------------------------------------- */
    CASE pResp:
        WHEN 9  THEN 
            ASSIGN 
                pClase = 2.
        WHEN 33 THEN 
            ASSIGN 
                pClase = 1.
        WHEN 30 THEN 
            ASSIGN 
                pClase = 3.
        OTHERWISE   
        ASSIGN 
            pClase = 1.   /* Resp 1 u otro sin regla → queda sin clase */
    END CASE.

    IF pClase > 0 THEN
        ASSIGN pMotivo = pMotivo + " → Clase " + STRING(pClase).
    ELSE
        ASSIGN pMotivo = pMotivo + " → Sin mapeo de clase para Resp " + STRING(pResp).
END PROCEDURE.


/* =====================================================================
   GET — Vista previa: muestra qué cambiaría SIN modificar nada.
   Parámetro pSoloSinResp:
     0 = todos los que no tienen clase
     1 = solo los que además no tienen responsable
   ===================================================================== */
@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetCorregirClase:
    DEFINE INPUT  PARAMETER pSoloSinResp AS INTEGER   NO-UNDO.  /* 0=todos  1=solo sin resp */
    DEFINE OUTPUT PARAMETER TABLE FOR ttDetalle.
    DEFINE OUTPUT PARAMETER TABLE FOR ttResumen.

    EMPTY TEMP-TABLE ttDetalle.
    EMPTY TEMP-TABLE ttResumen.
    ASSIGN 
        iSinResp  = 0  
        iConResp  = 0  
        iSinMapeo = 0.

    IF pSoloSinResp = ? THEN ASSIGN pSoloSinResp = 0.

    FOR EACH Cliente WHERE (Cliente.Id-ClaseCte = 0 OR Cliente.Id-ClaseCte = ?)
                      AND  Cliente.Id-Cliente > 11   
        AND Cliente.Activo NO-LOCK:

        /* Aplicar filtro opcional */
        IF pSoloSinResp = 1
            AND (Cliente.Id-Resp > 0 AND Cliente.Id-Resp <> ?) THEN NEXT.

        RUN DeterminarRespClase(
            INPUT  Cliente.Id-Resp,
            INPUT  Cliente.Id-Ciudad,
            INPUT  Cliente.Id-Giro,
            OUTPUT l-Responsable,
            OUTPUT l-Clase,
            OUTPUT cMotivo).

        IF Cliente.Id-Resp = 0 OR Cliente.Id-Resp = ? THEN
            ASSIGN iSinResp = iSinResp + 1.
        ELSE
            ASSIGN iConResp = iConResp + 1.

        IF l-Clase = 0 THEN ASSIGN iSinMapeo = iSinMapeo + 1.

        CREATE ttDetalle.
        ASSIGN
            ttDetalle.NumCliente    = Cliente.Id-Cliente
            ttDetalle.NombreCliente = Cliente.RazonSocial
            ttDetalle.RespAnterior  = Cliente.Id-Resp
            ttDetalle.RespNuevo     = l-Responsable
            ttDetalle.ClaseAnterior = Cliente.Id-ClaseCte
            ttDetalle.ClaseNueva    = l-Clase
            ttDetalle.Motivo        = cMotivo.
        RELEASE ttDetalle.
    END.

    /* Resumen */
    CREATE ttResumen.
    ASSIGN 
        ttResumen.Descripcion = "Sin responsable (se derivará de ciudad)"
        ttResumen.Cantidad    = iSinResp.
    RELEASE ttResumen.

    CREATE ttResumen.
    ASSIGN 
        ttResumen.Descripcion = "Con responsable, sin clase"
        ttResumen.Cantidad    = iConResp.
    RELEASE ttResumen.

    CREATE ttResumen.
    ASSIGN 
        ttResumen.Descripcion = "Sin mapeo de clase (Resp sin regla)"
        ttResumen.Cantidad    = iSinMapeo.
    RELEASE ttResumen.

    CREATE ttResumen.
    ASSIGN 
        ttResumen.Descripcion = "Total detectados"
        ttResumen.Cantidad    = iSinResp + iConResp.
    RELEASE ttResumen.

    CREATE ttResumen.
    ASSIGN 
        ttResumen.Descripcion = "Se actualizarían"
        ttResumen.Cantidad    = (iSinResp + iConResp) - iSinMapeo.
    RELEASE ttResumen.
END PROCEDURE.


/* =====================================================================
   POST — Ejecutar: aplica los cambios, un cliente por transacción.
   pSoloSinResp:
     0 = procesa todos los que no tienen clase
     1 = primero solo los que no tienen responsable ni clase
         (pasar 0 en segunda ejecución para completar los demás)
   ===================================================================== */
@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostCorregirClase:
    DEFINE INPUT  PARAMETER pSoloSinResp   AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER pMsg           AS CHARACTER NO-UNDO.
    DEFINE OUTPUT PARAMETER pActualizados  AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER pRespAsignados AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER pSinMapeo      AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER pBloqueados    AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER TABLE FOR ttDetalle.

    DEFINE BUFFER bCte FOR Cliente.

    EMPTY TEMP-TABLE ttDetalle.
    ASSIGN
        iActualizados  = 0
        iRespAsignados = 0
        iSinMapeo      = 0
        iBloqueados    = 0.

    IF pSoloSinResp = ? THEN ASSIGN pSoloSinResp = 0.



    FOR EACH Cliente WHERE (Cliente.Id-ClaseCte = 0 OR Cliente.Id-ClaseCte = ?)
                        AND Cliente.Id-Cliente > 11
        AND Cliente.Activo NO-LOCK:

        IF pSoloSinResp = 1
            AND (Cliente.Id-Resp > 0 AND Cliente.Id-Resp <> ?) THEN NEXT.

        CREATE ttPendientes.
        ASSIGN 
            ttPendientes.IdCliente = Cliente.Id-Cliente.
        RELEASE ttPendientes.
    END.

    /* Actualizar uno por uno — cada cliente es su propia transacción */
    FOR EACH ttPendientes NO-LOCK:

        DO TRANSACTION ON ERROR UNDO, NEXT:

            /* NO-WAIT: si el registro está bloqueado por otro proceso, no espera */
            FIND FIRST bCte WHERE bCte.Id-Cliente = ttPendientes.IdCliente
                EXCLUSIVE-LOCK NO-WAIT NO-ERROR.

            /* Registro bloqueado por otro usuario/proceso → saltar y registrar */
            IF LOCKED(bCte) THEN
            DO:
                CREATE ttDetalle.
                ASSIGN
                    ttDetalle.NumCliente    = ttPendientes.IdCliente
                    ttDetalle.NombreCliente = "(bloqueado)"
                    ttDetalle.RespAnterior  = 0
                    ttDetalle.ClaseAnterior = 0
                    ttDetalle.RespNuevo     = 0
                    ttDetalle.ClaseNueva    = 0
                    ttDetalle.Motivo        = "BLOQUEADO — en uso por otro proceso, se omite.".
                RELEASE ttDetalle.
                ASSIGN iBloqueados = iBloqueados + 1.
                UNDO, NEXT.
            END.

            /* Registro no encontrado (no debería ocurrir, pero se protege) */
            IF NOT AVAILABLE bCte THEN
                UNDO, NEXT.

            /* Determinar resp y clase con el registro ya bloqueado */
            RUN DeterminarRespClase(
                INPUT  bCte.Id-Resp,
                INPUT  bCte.Id-Ciudad,
                INPUT  bCte.Id-Giro,
                OUTPUT l-Responsable,
                OUTPUT l-Clase,
                OUTPUT cMotivo).

            IF l-Clase > 0 THEN
            DO:
                /* Caso A: mapeo completo → asigna Resp + Clase */
                ASSIGN
                    bCte.Id-Resp     = l-Responsable
                    bCte.Id-ClaseCte = l-Clase.
                CREATE ttDetalle.
                ASSIGN
                    ttDetalle.NumCliente    = bCte.Id-Cliente
                    ttDetalle.NombreCliente = bCte.RazonSocial
                    ttDetalle.RespAnterior  = bCte.Id-Resp
                    ttDetalle.ClaseAnterior = bCte.Id-ClaseCte
                    ttDetalle.RespNuevo     = l-Responsable
                    ttDetalle.ClaseNueva    = l-Clase
                    ttDetalle.Motivo        = cMotivo
                    iActualizados           = iActualizados + 1.
                RELEASE ttDetalle.
            END.
            ELSE IF (bCte.Id-Resp = 0 OR bCte.Id-Resp = ?) THEN
            DO:
                /* Caso B: sin resp y sin mapeo → asigna solo el Resp */
                ASSIGN bCte.Id-Resp = l-Responsable.
                CREATE ttDetalle.
                ASSIGN
                    ttDetalle.NumCliente    = bCte.Id-Cliente
                    ttDetalle.NombreCliente = bCte.RazonSocial
                    ttDetalle.RespAnterior  = 0
                    ttDetalle.ClaseAnterior = bCte.Id-ClaseCte
                    ttDetalle.RespNuevo     = l-Responsable
                    ttDetalle.ClaseNueva    = 0
                    ttDetalle.Motivo        = "RESP ASIGNADO — clase pendiente: " + cMotivo
                    iRespAsignados          = iRespAsignados + 1.
                RELEASE ttDetalle.
            END.
            ELSE
            DO:
                /* Caso C: ya tiene resp pero sin regla de clase → solo reportar */
                CREATE ttDetalle.
                ASSIGN
                    ttDetalle.NumCliente    = bCte.Id-Cliente
                    ttDetalle.NombreCliente = bCte.RazonSocial
                    ttDetalle.RespAnterior  = bCte.Id-Resp
                    ttDetalle.ClaseAnterior = bCte.Id-ClaseCte
                    ttDetalle.RespNuevo     = l-Responsable
                    ttDetalle.ClaseNueva    = 0
                    ttDetalle.Motivo        = "SIN ACTUALIZAR — " + cMotivo
                    iSinMapeo               = iSinMapeo + 1.
                RELEASE ttDetalle.
                UNDO, NEXT.   /* No hubo cambio; revierte la transacción vacía */
            END.

        END. /* TRANSACTION */

        IF AVAILABLE bCte THEN RELEASE bCte.

    END. /* FOR EACH ttPendientes */

    ASSIGN
        pActualizados  = iActualizados
        pRespAsignados = iRespAsignados
        pSinMapeo      = iSinMapeo
        pBloqueados    = iBloqueados
        pMsg           = STRING(iActualizados)  + " clientes con Resp+Clase asignados. "   +
                         STRING(iRespAsignados) + " con solo Resp asignado (clase pendiente). " +
                         STRING(iSinMapeo)      + " omitidos sin mapeo. "                   +
                         STRING(iBloqueados)    + " omitidos por bloqueo (reejecutar).".

    /* Enviar correo de evidencia solo si hubo al menos un cambio real */
    IF (iActualizados + iRespAsignados) > 0 THEN
        RUN EnviarCorreoEvidencia(
            INPUT pSoloSinResp,
            INPUT iActualizados,
            INPUT iRespAsignados,
            INPUT iSinMapeo,
            INPUT iBloqueados).     

END PROCEDURE.


/* =====================================================================
   Construye y envía el correo HTML de evidencia a desarrollo10.
   ===================================================================== */
PROCEDURE EnviarCorreoEvidencia:
    DEFINE INPUT PARAMETER piSoloSinResp   AS INTEGER NO-UNDO.
    DEFINE INPUT PARAMETER piActualizados  AS INTEGER NO-UNDO.
    DEFINE INPUT PARAMETER piRespAsignados AS INTEGER NO-UNDO.
    DEFINE INPUT PARAMETER piSinMapeo      AS INTEGER NO-UNDO.
    DEFINE INPUT PARAMETER piBloqueados    AS INTEGER NO-UNDO.

    DEFINE VARIABLE cAsunto       AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cModo         AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cFecha        AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cRutaHTML     AS CHARACTER NO-UNDO.
    DEFINE VARIABLE lCorreoOk     AS LOGICAL   NO-UNDO.
    DEFINE VARIABLE cHtml         AS LONGCHAR  NO-UNDO.
    DEFINE VARIABLE cFilas        AS LONGCHAR  NO-UNDO.
    DEFINE VARIABLE cFila         AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cBgFila       AS CHARACTER NO-UNDO.
    DEFINE VARIABLE iContFila     AS INTEGER   NO-UNDO.

    ASSIGN
        cFecha = STRING(DAY(TODAY),"99") + "/" +
                 STRING(MONTH(TODAY),"99") + "/" +
                 STRING(YEAR(TODAY),"9999")
        cModo  = IF piSoloSinResp = 1
                 THEN "Solo sin Responsable (SoloSinResp=1)"
                 ELSE "Todos sin Clase (SoloSinResp=0)"
        cAsunto = "Corrección Clase/Resp Clientes — " + cFecha +
                  " | " + STRING(piActualizados + piRespAsignados) + " actualizados".

    /* ===== Parte 1: cabecera estática hasta <tbody> ===== */
    cHtml =
'<!DOCTYPE html><html><head>' +
'<meta http-equiv="Content-Type" content="text/html; charset=iso-8859-1" />' +
'<title>Evidencia CorregirClaseCliente</title>' +
'</head>' +
'<body style="margin:0;padding:0;background-color:#f0f2f5;font-family:Arial,sans-serif;">' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#f0f2f5;padding:30px 0;">' +
'<tr><td align="center">' +
'<table width="700" cellpadding="0" cellspacing="0" border="0" style="background-color:#ffffff;">' +

/* HEADER */
'<tr><td style="background-color:#1a5276;padding:32px 40px;text-align:center;">' +
'<p style="margin:0 0 4px 0;font-family:Arial,sans-serif;font-size:10px;color:#aed6f1;letter-spacing:2px;text-transform:uppercase;">ABASTECEDORA DE OFICINAS SA DE CV</p>' +
'<h1 style="margin:0;color:#ffffff;font-size:20px;font-family:Arial,sans-serif;font-weight:bold;line-height:1.35;">Corrección de Clase y Responsable de Clientes</h1>' +
'<p style="margin:8px 0 0 0;font-family:Arial,sans-serif;font-size:12px;color:#aed6f1;">Evidencia de ejecución — Proceso automático</p>' +
'</td></tr>' +

/* AVISO AUTOMÁTICO */
'<tr><td style="padding:16px 40px 0 40px;">' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0">' +
'<tr><td style="background-color:#fffbea;padding:10px 18px;border-left:4px solid #f0b429;">' +
'<p style="margin:0;font-family:Arial,sans-serif;font-size:11px;color:#7d5a00;">' +
'&#128679;&nbsp; <strong>Correo automatico</strong> — Generado por el servicio REST CorregirClaseCliente.' +
' Esta evidencia queda registrada en desarrollo10 para auditoría.' +
'</p></td></tr></table></td></tr>' +

/* PARÁMETROS DE EJECUCIÓN */
'<tr><td style="padding:20px 40px 0 40px;">' +
'<p style="margin:0 0 8px 0;font-family:Arial,sans-serif;font-size:11px;color:#888888;font-weight:bold;text-transform:uppercase;letter-spacing:1.5px;">Parámetros de ejecución</p>' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="border:1px solid #e8e8e8;">' +
'<tr><td style="padding:9px 14px;font-size:12px;color:#888888;font-weight:bold;width:38%;background-color:#fafafa;border-bottom:1px solid #f0f0f0;">Fecha de ejecución</td>' +
'<td style="padding:9px 14px;font-size:13px;color:#222222;border-bottom:1px solid #f0f0f0;">' + cFecha + '</td></tr>' +
'<tr><td style="padding:9px 14px;font-size:12px;color:#888888;font-weight:bold;background-color:#fafafa;">Modo (SoloSinResp)</td>' +
'<td style="padding:9px 14px;font-size:13px;color:#222222;">' + cModo + '</td></tr>' +
'</table></td></tr>' +

/* RESUMEN */
'<tr><td style="padding:20px 40px 0 40px;">' +
'<p style="margin:0 0 8px 0;font-family:Arial,sans-serif;font-size:11px;color:#888888;font-weight:bold;text-transform:uppercase;letter-spacing:1.5px;">Resumen del proceso</p>' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="border:1px solid #e8e8e8;">' +
'<tr style="background-color:#1a5276;">' +
'<td style="padding:9px 14px;font-size:11px;color:#ffffff;font-weight:bold;">Concepto</td>' +
'<td style="padding:9px 14px;font-size:11px;color:#ffffff;font-weight:bold;text-align:center;width:120px;">Cantidad</td></tr>' +
'<tr><td style="padding:9px 14px;font-size:12px;color:#333333;border-bottom:1px solid #f0f0f0;">Clientes con Resp+Clase asignados</td>' +
'<td style="padding:9px 14px;font-size:13px;color:#1a5276;font-weight:bold;text-align:center;border-bottom:1px solid #f0f0f0;">' + STRING(piActualizados) + '</td></tr>' +
'<tr style="background-color:#fafafa;"><td style="padding:9px 14px;font-size:12px;color:#333333;border-bottom:1px solid #f0f0f0;">Clientes con solo Resp asignado (clase pendiente)</td>' +
'<td style="padding:9px 14px;font-size:13px;color:#d68910;font-weight:bold;text-align:center;border-bottom:1px solid #f0f0f0;">' + STRING(piRespAsignados) + '</td></tr>' +
'<tr><td style="padding:9px 14px;font-size:12px;color:#333333;border-bottom:1px solid #f0f0f0;">Omitidos sin mapeo de clase</td>' +
'<td style="padding:9px 14px;font-size:13px;color:#888888;font-weight:bold;text-align:center;border-bottom:1px solid #f0f0f0;">' + STRING(piSinMapeo) + '</td></tr>' +
'<tr style="background-color:#fafafa;"><td style="padding:9px 14px;font-size:12px;color:#333333;">Omitidos por bloqueo (reejecutar)</td>' +
'<td style="padding:9px 14px;font-size:13px;color:#c0392b;font-weight:bold;text-align:center;">' + STRING(piBloqueados) + '</td></tr>' +
'</table></td></tr>' +

/* DETALLE: encabezado tabla */
'<tr><td style="padding:20px 40px 0 40px;">' +
'<p style="margin:0 0 8px 0;font-family:Arial,sans-serif;font-size:11px;color:#888888;font-weight:bold;text-transform:uppercase;letter-spacing:1.5px;">Detalle por cliente</p>' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="border:1px solid #e8e8e8;font-size:11px;">' +
'<tr style="background-color:#2c3e50;">' +
'<td style="padding:8px 10px;color:#ffffff;font-weight:bold;width:8%;">No.</td>' +
'<td style="padding:8px 10px;color:#ffffff;font-weight:bold;width:30%;">Razón Social</td>' +
'<td style="padding:8px 10px;color:#ffffff;font-weight:bold;text-align:center;width:10%;">Resp Ant</td>' +
'<td style="padding:8px 10px;color:#ffffff;font-weight:bold;text-align:center;width:10%;">Resp Nuevo</td>' +
'<td style="padding:8px 10px;color:#ffffff;font-weight:bold;text-align:center;width:10%;">Clase Ant</td>' +
'<td style="padding:8px 10px;color:#ffffff;font-weight:bold;text-align:center;width:10%;">Clase Nueva</td>' +
'<td style="padding:8px 10px;color:#ffffff;font-weight:bold;">Motivo</td>' +
'</tr>'.

    /* ===== Parte 2: filas dinámicas ===== */
    ASSIGN
        cFilas      = ""
        iContFila   = 0.

    FOR EACH ttDetalle NO-LOCK BY ttDetalle.NumCliente:
        ASSIGN
            iContFila = iContFila + 1
            cBgFila   = IF iContFila MODULO 2 = 0
                        THEN "background-color:#fafafa;"
                        ELSE "background-color:#ffffff;".

        cFilas = cFilas +
            '<tr style="' + cBgFila + '">' +
            '<td style="padding:7px 10px;color:#555555;border-bottom:1px solid #f0f0f0;">' + STRING(ttDetalle.NumCliente) + '</td>' +
            '<td style="padding:7px 10px;color:#222222;border-bottom:1px solid #f0f0f0;">' + ttDetalle.NombreCliente + '</td>' +
            '<td style="padding:7px 10px;color:#888888;text-align:center;border-bottom:1px solid #f0f0f0;">' + STRING(ttDetalle.RespAnterior) + '</td>' +
            '<td style="padding:7px 10px;color:#1a5276;font-weight:bold;text-align:center;border-bottom:1px solid #f0f0f0;">' + STRING(ttDetalle.RespNuevo) + '</td>' +
            '<td style="padding:7px 10px;color:#888888;text-align:center;border-bottom:1px solid #f0f0f0;">' + STRING(ttDetalle.ClaseAnterior) + '</td>' +
            '<td style="padding:7px 10px;color:#1a5276;font-weight:bold;text-align:center;border-bottom:1px solid #f0f0f0;">' + STRING(ttDetalle.ClaseNueva) + '</td>' +
            '<td style="padding:7px 10px;color:#555555;border-bottom:1px solid #f0f0f0;">' + ttDetalle.Motivo + '</td>' +
            '</tr>'.
    END.

    IF iContFila = 0 THEN
        cFilas = '<tr><td colspan="7" style="padding:14px 10px;color:#888888;text-align:center;font-style:italic;">Sin detalle registrado en esta ejecución.</td></tr>'.

    cHtml = cHtml + cFilas.

    /* ===== Parte 3: cierre estático ===== */
    cHtml = cHtml +
'</table></td></tr>' +

/* FIRMA */
'<tr><td style="padding:24px 40px;border-top:1px solid #f0f0f0;">' +
'<p style="margin:0 0 2px 0;font-family:Arial,sans-serif;font-size:13px;color:#333333;font-weight:bold;">Sistemas / Desarrollo</p>' +
'<p style="margin:0;font-family:Arial,sans-serif;font-size:12px;color:#888888;">Abastecedora de Oficinas SA de CV</p>' +
'</td></tr>' +

/* FOOTER */
'<tr><td style="background-color:#2c3e50;padding:16px 40px;text-align:center;">' +
'<p style="margin:0 0 4px 0;font-family:Arial,sans-serif;font-size:11px;color:#bdc3c7;font-weight:bold;">ABASTECEDORA DE OFICINAS SA DE CV — ADOSA</p>' +
'<p style="margin:0;font-family:Arial,sans-serif;font-size:10px;color:#e74c3c;font-weight:bold;">&#9888; CORREO AUTOMATICO — SOLO PARA DESARROLLO10</p>' +
'</td></tr>' +

'</table></td></tr></table></body></html>'.

    /* Guardar HTML en disco y enviar */
    ASSIGN cRutaHTML = "/usr3/tmp/corregir_clase_" +
                       STRING(TODAY,"99999999") + "_" +
                       STRING(TIME) + ".html".

    COPY-LOB FROM cHtml TO FILE cRutaHTML NO-ERROR.
    OS-COMMAND SILENT VALUE("chmod 777 " + cRutaHTML).

    RUN programas/correo01_rest.p(
        INPUT  "desarrollo10@adosa.com.mx",
        INPUT  "",
        INPUT  "",
        INPUT  "",
        INPUT  "",
        INPUT  "",
        INPUT  cAsunto,
        INPUT  cRutaHTML,  
        OUTPUT lCorreoOk).


    CATCH e AS Progress.Lang.Error:
        LOG-MANAGER:WRITE-MESSAGE(
            SUBSTITUTE("CorregirClaseCliente | ERROR EnviarCorreoEvidencia: &1",
            e:GetMessage(1)), "SYSADMIN").
    END CATCH.     
END PROCEDURE.
