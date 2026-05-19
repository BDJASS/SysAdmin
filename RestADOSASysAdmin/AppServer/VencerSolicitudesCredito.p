@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : VencerSolicitudesCredito.p
    URL         : /Automatizaciones/VencerSolicitudesCredito
    Module      : SysAdmin - Automatizaciones de Credito
    Purpose     : Vencer automaticamente las solicitudes de credito que
                  superaron el tiempo limite sin ser atendidas.

    Description :
       - **POST** VencerSolicitudesCredito : Escanea SolCred con IdEstatus=1
                  y vence (IdEstatus=5) las que superaron 72 horas habiles.
                  Para registros sin hora registrada (Hora=0) aplica la regla
                  de 4 dias habiles.
                  Solo cuenta Lunes a Viernes; los fines de semana no corren.
                  Envia correo resumen al equipo de creditos si hay vencimientos.

    Notes       :
       - Controlado por URL.Parametro = "SOLCRED_AUTO_VENCER"  Valor="1"
       - Correos destino en URL.Parametro = "SOLCRED_VENCER_CORREOS"
         Formato: "correo1@dom;correo2@dom" (sin espacios).
         Si no existe el parametro usa la lista hardcoded de creditos.
       - Horas habiles: Lun-Vie, 72h para registros con Hora > 0.
       - Dias habiles: Lun-Vie, >= 4 dias para registros con Hora = 0.
    --------------------------------------------------------------------------
    Historial de cambios:
    --------------------------------------------------------------------------
    Fecha       Autor   Ticket   Descripcion
    ----------  ------  -------  ----------------------------------------------
    2026-05-18  SIS10   #2133    Creacion. Actualizacion automatica de estatus
                                 "Nueva" a "Vencida" despues de 72 horas habiles
                                 (Lun-Vie) sin gestion. Incluye regla de 4 dias
                                 habiles para registros historicos sin hora, y
                                 correo resumen al equipo de Creditos.
  ----------------------------------------------------------------------*/

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ***************************  Definitions  ************************** */

DEFINE TEMP-TABLE ttVencidas NO-UNDO
    FIELD IdSolicitud  AS INTEGER
    FIELD RazonSocial  AS CHARACTER
    FIELD RFCFiscal    AS CHARACTER
    FIELD FecReg       AS DATE
    FIELD Hora         AS INTEGER
    FIELD HorasHabiles AS DECIMAL
    FIELD Motivo       AS CHARACTER. /* "72h habiles" o "4 dias habiles" */

/* **********************  Internal Functions  *********************** */

FUNCTION CalcHorasHabiles RETURNS DECIMAL
    (INPUT dFecIni  AS DATE,
     INPUT iHoraIni AS INTEGER,
     INPUT dFecFin  AS DATE,
     INPUT iHoraFin AS INTEGER):
    /*  Calcula horas habiles (Lun-Vie) entre dos momentos.
        WEEKDAY: 1=Dom 2=Lun 3=Mar 4=Mie 5=Jue 6=Vie 7=Sab */
    DEFINE VARIABLE dCurrent AS DATE    NO-UNDO.
    DEFINE VARIABLE iDow     AS INTEGER NO-UNDO.
    DEFINE VARIABLE dTotal   AS DECIMAL NO-UNDO INITIAL 0.

    dCurrent = dFecIni.

    DO WHILE dCurrent <= dFecFin:
        iDow = WEEKDAY(dCurrent).

        IF iDow >= 2 AND iDow <= 6 THEN DO:
            IF dCurrent = dFecIni AND dCurrent = dFecFin THEN
                dTotal = dTotal + MAXIMUM((iHoraFin - iHoraIni), 0) / 3600.
            ELSE IF dCurrent = dFecIni THEN
                dTotal = dTotal + (86400 - iHoraIni) / 3600.
            ELSE IF dCurrent = dFecFin THEN
                dTotal = dTotal + iHoraFin / 3600.
            ELSE
                dTotal = dTotal + 24.
        END.

        dCurrent = dCurrent + 1.
    END.

    RETURN dTotal.
END FUNCTION.


FUNCTION CalcDiasHabiles RETURNS INTEGER
    (INPUT dFecIni AS DATE,
     INPUT dFecFin AS DATE):
    /*  Cuenta dias habiles (Lun-Vie) entre dFecIni y dFecFin
        sin incluir dFecIni (el dia de alta no cuenta). */
    DEFINE VARIABLE dCurrent AS DATE    NO-UNDO.
    DEFINE VARIABLE iDow     AS INTEGER NO-UNDO.
    DEFINE VARIABLE iTotal   AS INTEGER NO-UNDO INITIAL 0.

    dCurrent = dFecIni + 1.

    DO WHILE dCurrent <= dFecFin:
        iDow = WEEKDAY(dCurrent).
        IF iDow >= 2 AND iDow <= 6 THEN
            iTotal = iTotal + 1.
        dCurrent = dCurrent + 1.
    END.

    RETURN iTotal.
END FUNCTION.


/* **********************  Internal Procedures  *********************** */

PROCEDURE VencerRegistro:
    DEFINE INPUT  PARAMETER piIdSolicitud AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER plOk          AS LOGICAL   NO-UNDO.
    DEFINE OUTPUT PARAMETER pcMsg         AS CHARACTER NO-UNDO.

    DEFINE BUFFER bfSolCred FOR SolCred.

    FIND FIRST bfSolCred
        WHERE bfSolCred.IdSolicitud = piIdSolicitud
        EXCLUSIVE-LOCK NO-WAIT NO-ERROR.

    IF LOCKED bfSolCred THEN DO:
        ASSIGN
            plOk  = FALSE
            pcMsg = "Bloqueado".
        RETURN.
    END.

    IF NOT AVAILABLE bfSolCred THEN DO:
        ASSIGN
            plOk  = FALSE
            pcMsg = "No encontrado".
        RETURN.
    END.

    /* Verificar que siga en estatus 1 (pudo cambiar entre el FOR EACH y aqui) */
    IF bfSolCred.IdEstatus <> 1 THEN DO:
        RELEASE bfSolCred.
        ASSIGN
            plOk  = FALSE
            pcMsg = "Estatus ya no es 1".
        RETURN.
    END.  

    DO TRANSACTION ON ERROR UNDO, RETURN:
        ASSIGN
            bfSolCred.IdEstatus = 5.
        RELEASE bfSolCred.

        ASSIGN
            plOk  = TRUE
            pcMsg = "OK".

        CATCH e AS Progress.Lang.Error:
            ASSIGN
                plOk  = FALSE
                pcMsg = "Error: " + e:GetMessage(1).
            LOG-MANAGER:WRITE-MESSAGE(
                SUBSTITUTE("ERROR VencerRegistro: &1 | IdSolicitud=&2",
                e:GetMessage(1), STRING(piIdSolicitud)), "SYSADMIN").
        END CATCH.
    END. /* TRANSACTION */

    RETURN.
END PROCEDURE.   


/* **********************  Main Procedure (REST)  ********************* */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE VencerSolicitudesCredito:
    /*------------------------------------------------------------------------------
     Purpose: Vencer solicitudes de credito que superaron el tiempo limite.
     Notes:   POST sin parametros de entrada. Ejecutar mediante scheduler o manualmente.
              Regla: 72 horas habiles (Lun-Vie) desde FecReg+Hora.
                     4 dias habiles si Hora = 0 (registros sin hora).
    ------------------------------------------------------------------------------*/
    DEFINE OUTPUT PARAMETER oTotal   AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER oMensaje AS CHARACTER NO-UNDO.

    DEFINE VARIABLE cHabilitado   AS CHARACTER NO-UNDO INITIAL "0".
    DEFINE VARIABLE cCorreos      AS CHARACTER NO-UNDO.
    DEFINE VARIABLE dHorasHab     AS DECIMAL   NO-UNDO INITIAL 0.
    DEFINE VARIABLE iDiasHab      AS INTEGER   NO-UNDO INITIAL 0.
    DEFINE VARIABLE lOk           AS LOGICAL   NO-UNDO.
    DEFINE VARIABLE cMsg          AS CHARACTER NO-UNDO.
    DEFINE VARIABLE iVencidas     AS INTEGER   NO-UNDO INITIAL 0.
    DEFINE VARIABLE iOmitidas     AS INTEGER   NO-UNDO INITIAL 0.

    LOG-MANAGER:WRITE-MESSAGE(
        SUBSTITUTE(">>> VencerSolicitudesCredito inicio &1", STRING(NOW))
    ).

    /* ===== Verificar si el proceso esta habilitado ===== */
    FIND FIRST URL WHERE URL.Parametro = "SOLCRED_AUTO_VENCER" NO-LOCK NO-ERROR.
    IF AVAILABLE URL THEN
        cHabilitado = URL.Valor.   

    IF cHabilitado <> "1" THEN DO:
        ASSIGN
            oTotal   = 0
            oMensaje = "Proceso deshabilitado. Activar URL: SOLCRED_AUTO_VENCER = '1'.".
        RETURN.
    END.

    /* ===== Obtener lista de correos ===== */
    FIND FIRST URL WHERE URL.Parametro = "SOLCRED_VENCER_CORREOS" NO-LOCK NO-ERROR.
    IF AVAILABLE URL AND URL.Valor <> "" AND URL.Valor <> ? THEN
        cCorreos = URL.Valor.
    ELSE
        cCorreos = "jguajardo@adosa.com.mx;rcervantes@adosa.com.mx;creditos2@adosa.com.mx".

    /* Siempre incluir desarrollo */
    IF INDEX(cCorreos, "desarrollo10@adosa.com.mx") = 0 THEN
        cCorreos = cCorreos + ";desarrollo10@adosa.com.mx".

    /* ===== Limpiar tabla de resultados ===== */
    EMPTY TEMP-TABLE ttVencidas.

    /* ===== Escanear solicitudes pendientes ===== */
    FOR EACH SolCred
        WHERE SolCred.IdEstatus = 1
        NO-LOCK:
   
        ASSIGN  
            dHorasHab = 0   
            iDiasHab  = 0
            lOk       = FALSE   
            cMsg      = "".

        IF SolCred.Hora > 0 THEN DO:
            /* Registro con hora: regla de 72 horas habiles */
            dHorasHab = CalcHorasHabiles(SolCred.FecReg, SolCred.Hora, TODAY, TIME).

            IF dHorasHab >= 72 THEN DO:
                RUN VencerRegistro(
                    INPUT  SolCred.IdSolicitud,
                    OUTPUT lOk,
                    OUTPUT cMsg).

                IF lOk THEN DO:
                    iVencidas = iVencidas + 1.
                    CREATE ttVencidas.
                    ASSIGN
                        ttVencidas.IdSolicitud  = SolCred.IdSolicitud
                        ttVencidas.RazonSocial  = SolCred.RazonSocial
                        ttVencidas.RFCFiscal    = SolCred.RFCFiscal
                        ttVencidas.FecReg       = SolCred.FecReg
                        ttVencidas.Hora         = SolCred.Hora
                        ttVencidas.HorasHabiles = dHorasHab
                        ttVencidas.Motivo       = STRING(TRUNCATE(dHorasHab, 1)) + " horas habiles sin respuesta".
                END.
                ELSE
                    iOmitidas = iOmitidas + 1.

                LOG-MANAGER:WRITE-MESSAGE(
                    SUBSTITUTE("  IdSolicitud=&1 | HorasHab=&2 | &3: &4",
                    STRING(SolCred.IdSolicitud), STRING(TRUNCATE(dHorasHab, 1)),
                    (IF lOk THEN "VENCIDA" ELSE "OMITIDA"), cMsg)).
            END.
        END.
        ELSE DO:
            /* Registro sin hora: regla de 4 dias habiles */
            iDiasHab = CalcDiasHabiles(SolCred.FecReg, TODAY).

            IF iDiasHab >= 4 THEN DO:
                RUN VencerRegistro(
                    INPUT  SolCred.IdSolicitud,
                    OUTPUT lOk,
                    OUTPUT cMsg).

                IF lOk THEN DO:
                    iVencidas = iVencidas + 1.
                    CREATE ttVencidas.
                    ASSIGN
                        ttVencidas.IdSolicitud  = SolCred.IdSolicitud
                        ttVencidas.RazonSocial  = SolCred.RazonSocial
                        ttVencidas.RFCFiscal    = SolCred.RFCFiscal
                        ttVencidas.FecReg       = SolCred.FecReg
                        ttVencidas.Hora         = 0
                        ttVencidas.HorasHabiles = iDiasHab * 24
                        ttVencidas.Motivo       = STRING(iDiasHab) + " dias habiles sin respuesta".
                END.
                ELSE
                    iOmitidas = iOmitidas + 1.

                LOG-MANAGER:WRITE-MESSAGE(
                    SUBSTITUTE("  IdSolicitud=&1 | DiasHab=&2 | &3: &4",
                    STRING(SolCred.IdSolicitud), STRING(iDiasHab),
                    (IF lOk THEN "VENCIDA" ELSE "OMITIDA"), cMsg)).
            END.
        END.

    END. /* FOR EACH SolCred */

    /* ===== Enviar correo resumen si hubo vencimientos ===== */
    IF iVencidas > 0 THEN
        RUN EnviarCorreoVencimiento(
            INPUT cCorreos,
            INPUT iVencidas).

    ASSIGN
        oTotal   = iVencidas
        oMensaje = SUBSTITUTE("Proceso completado. Vencidas: &1. Omitidas (bloqueo): &2.",
                   STRING(iVencidas), STRING(iOmitidas)).

    LOG-MANAGER:WRITE-MESSAGE(
        SUBSTITUTE(">>> VencerSolicitudesCredito fin &1 | &2", STRING(NOW), oMensaje)
    ).

END PROCEDURE.

PROCEDURE EnviarCorreoVencimiento:
    DEFINE INPUT PARAMETER pcCorreos AS CHARACTER NO-UNDO.
    DEFINE INPUT PARAMETER piTotal   AS INTEGER   NO-UNDO.

    DEFINE VARIABLE cAsunto        AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cMailPara      AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cFechaHora     AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cContenidoHTML AS LONGCHAR  NO-UNDO.
    DEFINE VARIABLE cFilas         AS LONGCHAR  NO-UNDO.
    DEFINE VARIABLE cNombreArchivo AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cRutaHTML      AS CHARACTER NO-UNDO.

    ASSIGN
        cFechaHora = STRING(TODAY, "99/99/9999") + " " + STRING(TIME, "HH:MM:SS")
        cAsunto    = "SOLICITUDES VENCIDAS: " + STRING(piTotal) +
                     " solicitud(es) vencida(s) al " + STRING(TODAY, "99/99/9999")
        cMailPara  = pcCorreos.

    /* Armar filas de la tabla resumen.
       Cada </td> lleva CHR(10) para evitar que el SMTP parta la linea
       en medio de una etiqueta HTML al superar el limite de longitud. */
    FOR EACH ttVencidas:
        cFilas = cFilas +
            '<tr style="border-bottom:1px solid #eeeeee;">' + CHR(10) +
            '<td style="padding:8px;font-family:Arial,sans-serif;font-size:12px;color:#333333;font-weight:bold;">' +
            STRING(ttVencidas.IdSolicitud) + '</td>' + CHR(10) +
            '<td style="padding:8px;font-family:Arial,sans-serif;font-size:12px;color:#333333;">' +
            ttVencidas.RazonSocial + '</td>' + CHR(10) +
            '<td style="padding:8px;font-family:Arial,sans-serif;font-size:12px;color:#333333;">' +
            ttVencidas.RFCFiscal + '</td>' + CHR(10) +
            '<td style="padding:8px;font-family:Arial,sans-serif;font-size:12px;color:#333333;">' +
            STRING(ttVencidas.FecReg, "99/99/9999") + '</td>' + CHR(10) +
            '<td style="padding:8px;font-family:Arial,sans-serif;font-size:12px;color:#333333;">' +
            ttVencidas.Motivo + '</td>' + CHR(10) +
            '</tr>' + CHR(10).
    END.

    /* Parte 1: todo el HTML hasta el <tbody> (antes de las filas dinamicas) */
    cContenidoHTML =
'<!DOCTYPE html>' +
'<html><head>' +
'<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />' +
'<meta charset="UTF-8">' +
'<title>SOLICITUDES VENCIDAS</title>' +
'</head>' +
'<body style="margin:0;padding:0;background-color:#f4f4f4;font-family:Arial,sans-serif;">' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#f4f4f4;padding:20px 0;">' +
'<tr><td align="center">' +
'<table width="650" cellpadding="0" cellspacing="0" border="0" style="background-color:#ffffff;">' +
'<tr><td style="background-color:#e67e22;padding:30px;text-align:center;">' +
'<h1 style="margin:0;color:#ffffff;font-size:24px;font-family:Arial,sans-serif;font-weight:bold;">SOLICITUDES DE CREDITO VENCIDAS</h1>' +
'<p style="margin:10px 0 0 0;color:#ffffff;font-size:14px;font-family:Arial,sans-serif;">Automatizacion de Vencimiento - Sistema ADOSA</p>' +
'</td></tr>' +
'<tr><td style="padding:30px;">' +
'<p style="margin:0 0 20px 0;font-family:Arial,sans-serif;font-size:14px;color:#333333;line-height:1.6;">' +
'El proceso automatico de vencimiento ejecutado el <strong>' + cFechaHora + '</strong> ' +
'encontro <strong>' + STRING(piTotal) + '</strong> solicitud(es) que superaron el tiempo limite ' +
'sin ser atendidas y fueron marcadas como <strong style="color:#e67e22;">Vencidas</strong>.</p>' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#fff8f0;padding:15px;margin-bottom:20px;border-left:4px solid #e67e22;">' +
'<tr><td>' +
'<h3 style="margin:0 0 8px 0;font-family:Arial,sans-serif;font-size:13px;color:#a04000;">CRITERIOS APLICADOS</h3>' +
'<p style="margin:0;font-family:Arial,sans-serif;font-size:12px;color:#666666;line-height:1.8;">' +
'&#10003; Aplica unicamente a solicitudes <strong>nuevas</strong>.<br>' +
'&#10003; <strong>72 horas habiles</strong> sin respuesta desde el registro (Lunes a Viernes).<br>' +
'&#10003; Fines de semana <strong>no</strong> se contabilizan.' +
'</p>' +
'</td></tr></table>' +
'<h2 style="margin:0 0 15px 0;font-family:Arial,sans-serif;font-size:16px;color:#333333;font-weight:bold;">DETALLE DE SOLICITUDES VENCIDAS</h2>' +
'<table width="100%" cellpadding="0" cellspacing="0" border="1" style="border-collapse:collapse;border-color:#dddddd;">' +
'<thead>' +
'<tr style="background-color:#e67e22;">' +
'<th style="padding:10px;font-family:Arial,sans-serif;font-size:12px;color:#ffffff;text-align:left;">ID</th>' +
'<th style="padding:10px;font-family:Arial,sans-serif;font-size:12px;color:#ffffff;text-align:left;">Razon Social</th>' +
'<th style="padding:10px;font-family:Arial,sans-serif;font-size:12px;color:#ffffff;text-align:left;">RFC</th>' +
'<th style="padding:10px;font-family:Arial,sans-serif;font-size:12px;color:#ffffff;text-align:left;">Fecha Reg.</th>' +
'<th style="padding:10px;font-family:Arial,sans-serif;font-size:12px;color:#ffffff;text-align:left;">Motivo</th>' +
'</tr>' +
'</thead>' +
'<tbody>'.

    /* Parte 2: filas dinamicas — LONGCHAR concatenado por separado */
    cContenidoHTML = cContenidoHTML + cFilas.

    /* Parte 3: cierre de tabla y resto del correo */
    cContenidoHTML = cContenidoHTML +
'</tbody></table>' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#fdf2f2;padding:18px 20px;margin-top:20px;border-left:4px solid #c0392b;">' +
'<tr><td>' +
'<p style="margin:0 0 6px 0;font-family:Arial,sans-serif;font-size:13px;color:#7b241c;font-weight:bold;">AVISO - USO INTERNO EQUIPO DE CREDITOS</p>' +
'<p style="margin:0;font-family:Arial,sans-serif;font-size:12px;color:#555555;line-height:1.7;">' +
'Esta informacion es <strong>exclusiva para el equipo de Creditos</strong>. ' +
'El cliente <strong>no ha sido notificado</strong> de que su solicitud fue desactivada por el sistema.<br>' +
'Por favor darle seguimiento y, si aplica, orientarlo para que presente una nueva solicitud.' +
'</p>' +
'</td></tr></table>' +
'</td></tr>' +
'<tr><td style="background-color:#f8f9fa;padding:20px;text-align:center;border-top:1px solid #eeeeee;">' +
'<p style="margin:0 0 5px 0;font-family:Arial,sans-serif;font-size:11px;color:#666666;font-weight:bold;">ABASTECEDORA DE OFICINAS SA DE CV | Todos los derechos reservados.</p>' +
'<p style="margin:5px 0 0 0;font-family:Arial,sans-serif;font-size:11px;color:#999999;">Mensaje automatico. Por favor no responder a este correo.</p>' +
'</td></tr>' +
'</table></td></tr></table>' +
'</body></html>'.

    /* Guardar HTML en archivo temporal */
    ASSIGN
        cNombreArchivo = "vencidas_sol_" + STRING(TODAY, "99999999") + "_" +
                         REPLACE(STRING(TIME, "HH:MM:SS"), ":", "") + ".html"
        cRutaHTML      = "/usr3/tmp/" + cNombreArchivo.

    COPY-LOB FROM cContenidoHTML TO FILE cRutaHTML NO-ERROR.
    OS-COMMAND SILENT VALUE("chmod 777 " + cRutaHTML).

    LOG-MANAGER:WRITE-MESSAGE("  Archivo HTML vencimiento generado: " + cRutaHTML).

    {programas/inva0007.i
        &Asunto     = "cAsunto"
        &contenido  = "cContenidoHTML"   
        &Iniciales  = "'sis10'"
        &Direccion  = "cMailPara"
        &Refer      = "'DIRECTO'"
        &Attachment = ""
    }

    LOG-MANAGER:WRITE-MESSAGE(
        SUBSTITUTE(">>> Correo vencimiento enviado | Total=&1 | Destinatarios=&2",
        STRING(piTotal), cMailPara)
    ).

    CATCH e AS Progress.Lang.Error:
        LOG-MANAGER:WRITE-MESSAGE(
            SUBSTITUTE("ERROR EnviarCorreoVencimiento: &1", e:GetMessage(1)), "SYSADMIN").
    END CATCH.

END PROCEDURE.   
