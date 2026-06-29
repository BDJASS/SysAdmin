@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : VencerSolicitudesCredito.p
    URL         : /Automatizaciones/VencerSolicitudesCredito
    Module      : SysAdmin - Automatizaciones de Credito
    Purpose     : Vencer automaticamente las solicitudes de credito que
                  superaron el tiempo limite sin ser atendidas.
                  Notifica individualmente al cliente via correo electronico.

    Description :
       - **POST** VencerSolicitudesCredito : Escanea SolCred con IdEstatus=1
                  y vence (IdEstatus=5) las que superaron 5 dias calendario
                  desde FecReg (incluye fines de semana).
                  Envia correo individual al cliente (TO) con CC al vendedor
                  dueno de la cuenta y al area de Creditos, y BCC al equipo
                  de Sistemas.

    Notes       :
       - Controlado por URL.Parametro = "SOLCRED_AUTO_VENCER"  Valor="1"
       - Correos del area de creditos en URL.Parametro = "SOLCRED_VENCER_CORREOS"
         Formato: "correo1@dom;correo2@dom" (sin espacios).
         Si no existe el parametro usa la lista hardcoded de creditos.
       - Regla: (TODAY - SolCred.FecReg) >= 5 dias calendario.
       - Vendedor resuelto via: SolCred.Vendedor -> Vendedor.Id-Vendedor
         -> Vendedor.Iniciales -> Usuario.Id-User -> Usuario.e-mail /
         Usuario.nom-usuario
       - BCC siempre: desarrollo10@adosa.com.mx; desarrollo8@adosa.com.mx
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
    2026-05-19  SIS10   #2133    Ajuste por solicitud del equipo de Creditos:
                                 regla cambiada a 5 dias calendario (incluye
                                 fines de semana) en lugar de 72 horas habiles.
                                 Se unifico el criterio para todos los registros
                                 (con y sin hora). Al usuario se le sigue
                                 comunicando "72 horas" como tiempo limite.
    2026-05-22  SIS10   #2195    Notificacion individual al cliente. Se reemplaza
                                 correo resumen al equipo por correo directo al
                                 cliente (TO) con CC al vendedor dueno de la cuenta
                                 y al area de Creditos. Se resuelve correo y nombre
                                 del vendedor via Vendedor -> Usuario. Se agrega
                                 campo SolCred.Asignado al correo si tiene valor.
                                 BCC fijo a equipo de Sistemas (desarrollo10/8).
                                 Envio via correo01_rest.p (TO/CC/BCC nativos).
  ----------------------------------------------------------------------*/

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ***************************  Definitions  ************************** */

DEFINE TEMP-TABLE ttVencidas NO-UNDO
    FIELD IdSolicitud       AS INTEGER
    FIELD RazonSocial       AS CHARACTER
    FIELD RFCFiscal         AS CHARACTER
    FIELD FecReg            AS DATE
    FIELD Hora              AS INTEGER
    FIELD DiasTranscurridos AS INTEGER
    FIELD Motivo            AS CHARACTER
    FIELD CorreoCliente     AS CHARACTER
    FIELD IdVendedor        AS CHARACTER
    FIELD NombreVendedor    AS CHARACTER
    FIELD CorreoVendedor    AS CHARACTER
    FIELD Asignado          AS CHARACTER.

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
            bfSolCred.IdEstatus = 5
            bfSolCred.FecAlta   = TODAY.  /* Ticket 2130: fecha de vencimiento */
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
              Enviar notificacion individual al cliente con CC a vendedor y creditos
              y BCC al equipo de Sistemas.
     Notes:   POST sin parametros de entrada. Ejecutar mediante scheduler o manualmente.
              Regla: (TODAY - SolCred.FecReg) >= 5 dias calendario (incluye fines de semana).
    ------------------------------------------------------------------------------*/
    DEFINE OUTPUT PARAMETER oTotal   AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER oMensaje AS CHARACTER NO-UNDO.

    DEFINE VARIABLE cHabilitado        AS CHARACTER NO-UNDO INITIAL "0".
    DEFINE VARIABLE cCorreosCreditos   AS CHARACTER NO-UNDO.
    DEFINE VARIABLE iDiasTranscurridos AS INTEGER   NO-UNDO INITIAL 0.
    DEFINE VARIABLE lOk                AS LOGICAL   NO-UNDO.
    DEFINE VARIABLE cMsg               AS CHARACTER NO-UNDO.
    DEFINE VARIABLE iVencidas          AS INTEGER   NO-UNDO INITIAL 0.
    DEFINE VARIABLE iOmitidas          AS INTEGER   NO-UNDO INITIAL 0.
    DEFINE VARIABLE cCorreoVendedor    AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cNombreVendedor    AS CHARACTER NO-UNDO.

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

    /* ===== Correos del area de creditos (CC) =====
       desarrollo10 y desarrollo8 van en BCC dentro de EnviarCorreoClienteVencido. */
    FIND FIRST URL WHERE URL.Parametro = "SOLCRED_VENCER_CORREOS" NO-LOCK NO-ERROR.
    IF AVAILABLE URL AND URL.Valor <> "" AND URL.Valor <> ? THEN
        cCorreosCreditos = URL.Valor.
    ELSE
        cCorreosCreditos = "jguajardo@adosa.com.mx;rcervantes@adosa.com.mx;creditos2@adosa.com.mx".

    /* ===== Limpiar tabla de resultados ===== */
    EMPTY TEMP-TABLE ttVencidas.

    /* ===== Escanear solicitudes pendientes ===== */
    FOR EACH SolCred
        WHERE SolCred.IdEstatus = 1
          AND (TODAY - SolCred.FecReg) >= 6
        NO-LOCK:

        ASSIGN
            iDiasTranscurridos = TODAY - SolCred.FecReg
            lOk                = FALSE
            cMsg               = ""
            cCorreoVendedor    = ""
            cNombreVendedor    = "".

        /* Resolver nombre y correo del vendedor:
           SolCred.Vendedor -> Vendedor.Id-Vendedor -> Vendedor.Iniciales
                            -> Usuario.Id-User -> Usuario.e-mail / nom-usuario */
        FIND FIRST Vendedor
            WHERE Vendedor.Id-Vendedor = SolCred.Vendedor
            NO-LOCK NO-ERROR.
        IF AVAILABLE Vendedor
            AND Vendedor.Iniciales <> ""
            AND Vendedor.Iniciales <> ? THEN
        DO:
            FIND FIRST Usuario
                WHERE Usuario.Id-User = Vendedor.Iniciales
                NO-LOCK NO-ERROR.
            IF AVAILABLE Usuario THEN
                ASSIGN
                    cCorreoVendedor = Usuario.e-mail
                    cNombreVendedor = Usuario.nom-usuario.
        END.

        RUN VencerRegistro(
            INPUT  SolCred.IdSolicitud,
            OUTPUT lOk,
            OUTPUT cMsg).

        IF lOk THEN DO:
            iVencidas = iVencidas + 1.
            CREATE ttVencidas.
            ASSIGN
                ttVencidas.IdSolicitud       = SolCred.IdSolicitud
                ttVencidas.RazonSocial       = SolCred.RazonSocial
                ttVencidas.RFCFiscal         = SolCred.RFCFiscal
                ttVencidas.FecReg            = SolCred.FecReg
                ttVencidas.Hora              = SolCred.Hora
                ttVencidas.DiasTranscurridos = iDiasTranscurridos
                ttVencidas.Motivo            = STRING(iDiasTranscurridos) + " dias sin respuesta"
                ttVencidas.CorreoCliente     = SolCred.Correo
                ttVencidas.IdVendedor        = SolCred.Vendedor
                ttVencidas.NombreVendedor    = cNombreVendedor
                ttVencidas.CorreoVendedor    = cCorreoVendedor
                ttVencidas.Asignado          = SolCred.Asignado.
        END.
        ELSE
            iOmitidas = iOmitidas + 1.

        LOG-MANAGER:WRITE-MESSAGE(
            SUBSTITUTE("  IdSolicitud=&1 | Dias=&2 | &3: &4",
            STRING(SolCred.IdSolicitud), STRING(iDiasTranscurridos),
            (IF lOk THEN "VENCIDA" ELSE "OMITIDA"), cMsg)).

    END. /* FOR EACH SolCred */

    /* ===== Enviar correo individual por cada solicitud vencida ===== */
    FOR EACH ttVencidas NO-LOCK:
        RUN EnviarCorreoClienteVencido(
            INPUT ttVencidas.IdSolicitud,
            INPUT ttVencidas.RazonSocial,
            INPUT ttVencidas.RFCFiscal,
            INPUT ttVencidas.FecReg,
            INPUT ttVencidas.DiasTranscurridos,
            INPUT ttVencidas.CorreoCliente,
            INPUT ttVencidas.NombreVendedor,
            INPUT ttVencidas.CorreoVendedor,
            INPUT ttVencidas.Asignado,
            INPUT cCorreosCreditos).
    END.

    ASSIGN
        oTotal   = iVencidas
        oMensaje = SUBSTITUTE("Proceso completado. Vencidas: &1. Omitidas (bloqueo): &2.",
                   STRING(iVencidas), STRING(iOmitidas)).

    LOG-MANAGER:WRITE-MESSAGE(
        SUBSTITUTE(">>> VencerSolicitudesCredito fin &1 | &2", STRING(NOW), oMensaje)
    ).

END PROCEDURE.


PROCEDURE EnviarCorreoClienteVencido:
    DEFINE INPUT PARAMETER piIdSolicitud    AS INTEGER   NO-UNDO.
    DEFINE INPUT PARAMETER pcRazonSocial    AS CHARACTER NO-UNDO.
    DEFINE INPUT PARAMETER pcRFC            AS CHARACTER NO-UNDO.
    DEFINE INPUT PARAMETER pdFecReg         AS DATE      NO-UNDO.
    DEFINE INPUT PARAMETER piDias           AS INTEGER   NO-UNDO.
    DEFINE INPUT PARAMETER pcCorreoCliente  AS CHARACTER NO-UNDO.
    DEFINE INPUT PARAMETER pcNombreVendedor AS CHARACTER NO-UNDO.
    DEFINE INPUT PARAMETER pcCorreoVendedor AS CHARACTER NO-UNDO.
    DEFINE INPUT PARAMETER pcAsignado       AS CHARACTER NO-UNDO.
    DEFINE INPUT PARAMETER pcCorreosCC      AS CHARACTER NO-UNDO.

    DEFINE VARIABLE cAsunto          AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cMailCC          AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cMailBCC         AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cFecVencimiento  AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cFecReg          AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cContenidoHTML   AS LONGCHAR  NO-UNDO.
    DEFINE VARIABLE cCuerpoA         AS LONGCHAR  NO-UNDO.
    DEFINE VARIABLE cTarjetaVendedor AS LONGCHAR  NO-UNDO.
    DEFINE VARIABLE cTarjetaAsignado AS LONGCHAR  NO-UNDO.
    DEFINE VARIABLE cNombreArchivo   AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cRutaHTML        AS CHARACTER NO-UNDO.
    DEFINE VARIABLE lCorreoOk        AS LOGICAL   NO-UNDO.

    /* Sin correo de cliente no hay a quien notificar */
    IF pcCorreoCliente = "" OR pcCorreoCliente = ? THEN DO:
        LOG-MANAGER:WRITE-MESSAGE(
            SUBSTITUTE("  AVISO: IdSolicitud=&1 sin correo cliente. Notificacion omitida.",
            STRING(piIdSolicitud))).
        RETURN.
    END.

    ASSIGN
        cFecReg         = STRING(pdFecReg, "99/99/9999")
        cFecVencimiento = STRING(TODAY,    "99/99/9999")
        cAsunto         = "Aviso de vencimiento - Solicitud de linea de credito Folio #" +
                          STRING(piIdSolicitud).

    /* CC = vendedor (si tiene correo) + area de creditos */
    cMailCC = pcCorreosCC.
    IF pcCorreoVendedor <> "" AND pcCorreoVendedor <> ? THEN
        IF INDEX(cMailCC, pcCorreoVendedor) = 0 THEN
            cMailCC = pcCorreoVendedor + ";" + cMailCC.

    /* BCC = equipo de Sistemas (siempre, copia oculta) */
    cMailBCC = "desarrollo10@adosa.com.mx;desarrollo8@adosa.com.mx".

    /* ===== Tarjeta del vendedor (solo si tiene nombre o correo) ===== */
    IF (pcNombreVendedor <> "" AND pcNombreVendedor <> ?)
    OR (pcCorreoVendedor <> "" AND pcCorreoVendedor <> ?) THEN
    DO:
        cTarjetaVendedor =
'<tr><td style="padding:6px 0 0 0;">' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#fafafa;border:1px solid #e8e8e8;">' +
'<tr><td style="padding:15px 18px;">' +
'<p style="margin:0 0 3px 0;font-family:Arial,sans-serif;font-size:10px;color:#aaaaaa;text-transform:uppercase;letter-spacing:1px;">Agente de Ventas</p>' +
'<p style="margin:0 0 3px 0;font-family:Arial,sans-serif;font-size:13px;color:#222222;font-weight:bold;">' +
(IF pcNombreVendedor <> "" AND pcNombreVendedor <> ? THEN pcNombreVendedor ELSE "Agente asignado") +
'</p>' +
(IF pcCorreoVendedor <> "" AND pcCorreoVendedor <> ?
 THEN '<p style="margin:0;font-family:Arial,sans-serif;font-size:12px;color:#2980b9;">' + pcCorreoVendedor + '</p>'
 ELSE '') +
'</td></tr></table>' +
'</td></tr>'.
    END.   

    /* ===== Tarjeta del asignado (solo si el campo tiene valor) ===== */
    IF pcAsignado <> "" AND pcAsignado <> ? THEN
    DO:  
        cTarjetaAsignado =
'<tr><td style="padding:6px 0 0 0;">' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#fafafa;border:1px solid #e8e8e8;">' +
'<tr><td style="padding:15px 18px;">' +
'<p style="margin:0 0 3px 0;font-family:Arial,sans-serif;font-size:10px;color:#aaaaaa;text-transform:uppercase;letter-spacing:1px;">Asesor Asignado  - Seguimiento de su solicitud</p>' +
'<p style="margin:0 0 3px 0;font-family:Arial,sans-serif;font-size:13px;color:#222222;font-weight:bold;">' + pcAsignado + '</p>' +
'<p style="margin:0;font-family:Arial,sans-serif;font-size:12px;color:#666666;">Equipo de Creditos</p>' +
'</td></tr></table>' +
'</td></tr>'.
    END.

    /* ===== Parte 1: cabecera hasta la tabla de detalle ===== */
    cContenidoHTML =
'<!DOCTYPE html>' +
'<html><head>' +
'<meta http-equiv="Content-Type" content="text/html; charset=utf-8" />' +
'<meta charset="UTF-8">' +
'<title>Aviso de vencimiento de solicitud de credito</title>' +
'</head>' +
'<body style="margin:0;padding:0;background-color:#f0f2f5;font-family:Arial,sans-serif;">' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#f0f2f5;padding:30px 0;">' +
'<tr><td align="center">' +
'<table width="620" cellpadding="0" cellspacing="0" border="0" style="background-color:#ffffff;">' +

/* HEADER */
'<tr><td style="background-color:#c0392b;padding:36px 40px;text-align:center;">' +
'<p style="margin:0 0 6px 0;font-family:Arial,sans-serif;font-size:11px;color:#f5b7b1;letter-spacing:2px;text-transform:uppercase;">ABASTECEDORA DE OFICINAS SA DE CV</p>' +
'<h1 style="margin:0;color:#ffffff;font-size:22px;font-family:Arial,sans-serif;font-weight:bold;line-height:1.35;">Aviso de Vencimiento de Solicitud<br>de Linea de Credito</h1>' +
'<div style="margin:16px auto 0;width:50px;height:2px;background-color:rgba(255,255,255,0.35);"></div>' +
'</td></tr>' +

/* BANNER: solicitud vencida */
'<tr><td style="padding:0 40px;">' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0">' +
'<tr><td style="background-color:#fdf2f2;padding:13px 18px;border-left:4px solid #c0392b;">' +
'<p style="margin:0;font-family:Arial,sans-serif;font-size:13px;color:#922b21;font-weight:bold;">' +
'&#9888;&nbsp; Su solicitud ha vencido por falta de actividad en el periodo establecido.' +
'</p>' +
'</td></tr>' +
'</table>' +
'</td></tr>' +

/* AVISO CORREO AUTOMATICO */
'<tr><td style="padding:4px 40px 0 40px;">' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0">' +
'<tr><td style="background-color:#fffbea;padding:10px 18px;border-left:4px solid #f0b429;">' +
'<p style="margin:0;font-family:Arial,sans-serif;font-size:11px;color:#7d5a00;">' +
'&#128679;&nbsp; <strong>Mensaje automatico</strong>  - Este correo es generado por el sistema.' +
' Por favor <strong>no responda</strong> a este mensaje.' +
' Para cualquier consulta comuniquese directamente con el <strong>Area de Creditos</strong>.' +
'</p>' +
'</td></tr>' +
'</table>' +
'</td></tr>' +

/* SALUDO Y CUERPO */
'<tr><td style="padding:28px 40px 0 40px;">' +
'<p style="margin:0 0 14px 0;font-family:Arial,sans-serif;font-size:14px;color:#444444;line-height:1.7;">' +
'Estimado(a) cliente de <strong>' + pcRazonSocial + '</strong>,' +
'</p>' +
'<p style="margin:0 0 14px 0;font-family:Arial,sans-serif;font-size:14px;color:#444444;line-height:1.7;">' +
'Por medio del presente le informamos que la solicitud de apertura de <strong>linea de credito</strong> ' +
'registrada en nuestro sistema ha <strong style="color:#c0392b;">vencido</strong>, ya que no se registro ' +
'ninguna actividad o avance dentro del plazo establecido de <strong>5 dias habiles</strong> ' +
'a partir de la emision del folio de invitacion correspondiente.' +
'</p>' +
'</td></tr>' +

/* DETALLE DE LA SOLICITUD */
'<tr><td style="padding:20px 40px;">' +
'<p style="margin:0 0 10px 0;font-family:Arial,sans-serif;font-size:11px;color:#888888;font-weight:bold;text-transform:uppercase;letter-spacing:1.5px;">Datos de su solicitud</p>' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="border:1px solid #e8e8e8;">' +

'<tr><td style="padding:11px 16px;font-family:Arial,sans-serif;font-size:12px;color:#888888;font-weight:bold;width:42%;border-bottom:1px solid #f0f0f0;background-color:#fafafa;">Folio de solicitud</td>' +
'<td style="padding:11px 16px;font-family:Arial,sans-serif;font-size:13px;color:#222222;font-weight:bold;border-bottom:1px solid #f0f0f0;"># ' + STRING(piIdSolicitud) + '</td></tr>' +

'<tr><td style="padding:11px 16px;font-family:Arial,sans-serif;font-size:12px;color:#888888;font-weight:bold;border-bottom:1px solid #f0f0f0;background-color:#fafafa;">Empresa / Razon social</td>' +
'<td style="padding:11px 16px;font-family:Arial,sans-serif;font-size:12px;color:#333333;border-bottom:1px solid #f0f0f0;">' + pcRazonSocial + '</td></tr>' +

'<tr><td style="padding:11px 16px;font-family:Arial,sans-serif;font-size:12px;color:#888888;font-weight:bold;border-bottom:1px solid #f0f0f0;background-color:#fafafa;">RFC</td>' +
'<td style="padding:11px 16px;font-family:Arial,sans-serif;font-size:12px;color:#333333;font-family:Courier New,monospace;border-bottom:1px solid #f0f0f0;">' + pcRFC + '</td></tr>' +

'<tr><td style="padding:11px 16px;font-family:Arial,sans-serif;font-size:12px;color:#888888;font-weight:bold;border-bottom:1px solid #f0f0f0;background-color:#fafafa;">Fecha de registro del folio</td>' +
'<td style="padding:11px 16px;font-family:Arial,sans-serif;font-size:12px;color:#333333;border-bottom:1px solid #f0f0f0;">' + cFecReg + '</td></tr>' +

'<tr><td style="padding:11px 16px;font-family:Arial,sans-serif;font-size:12px;color:#888888;font-weight:bold;border-bottom:1px solid #f0f0f0;background-color:#fafafa;">Fecha de vencimiento</td>' +
'<td style="padding:11px 16px;font-family:Arial,sans-serif;font-size:12px;color:#c0392b;font-weight:bold;border-bottom:1px solid #f0f0f0;">' + cFecVencimiento + '</td></tr>' +

'<tr><td style="padding:11px 16px;font-family:Arial,sans-serif;font-size:12px;color:#888888;font-weight:bold;background-color:#fafafa;">Motivo</td>' +
'<td style="padding:11px 16px;font-family:Arial,sans-serif;font-size:12px;color:#555555;">Inactividad de ' + STRING(piDias) + ' dias desde la emision del folio.</td></tr>' +

'</table>' +
'</td></tr>'.

    /* ===== Parte 2: "retomar" + tarjetas de contacto + firma + footer ===== */
    cCuerpoA =

/* RETOMAR PROCESO */
'<tr><td style="padding:0 40px 22px 40px;">' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#f4f8fd;padding:20px;border-left:4px solid #2980b9;">' +
'<tr><td>' +
'<p style="margin:0 0 7px 0;font-family:Arial,sans-serif;font-size:13px;color:#1a5276;font-weight:bold;">¿Desea continuar con el proceso?</p>' +
'<p style="margin:0;font-family:Arial,sans-serif;font-size:13px;color:#555555;line-height:1.75;">' +
'Si continua interesado(a) en obtener su linea de credito, con gusto podemos brindarle seguimiento. ' +
'Le invitamos a comunicarse con su <strong>agente de ventas</strong> o con nuestra ' +
'<strong>Area de Creditos</strong>, donde le orientaremos sobre los pasos para presentar una nueva solicitud.' +
'</p>' +
'</td></tr>' +
'</table>' +
'</td></tr>' +

/* CONTACTO  - encabezado + tarjeta fija de Jazmin */
'<tr><td style="padding:0 40px 0 40px;">' +
'<p style="margin:0 0 10px 0;font-family:Arial,sans-serif;font-size:11px;color:#888888;font-weight:bold;text-transform:uppercase;letter-spacing:1.5px;">Canales de atencion</p>' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0">' +

/* Tarjeta fija: Jazmin Guajardo */
'<tr><td>' +
'<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#fafafa;border:1px solid #e8e8e8;">' +
'<tr><td style="padding:15px 18px;">' +
'<p style="margin:0 0 3px 0;font-family:Arial,sans-serif;font-size:10px;color:#aaaaaa;text-transform:uppercase;letter-spacing:1px;">Area de Creditos  - Contacto directo</p>' +
'<p style="margin:0 0 3px 0;font-family:Arial,sans-serif;font-size:13px;color:#222222;font-weight:bold;">Jazmin Guajardo</p>' +
'<p style="margin:0;font-family:Arial,sans-serif;font-size:12px;color:#2980b9;">jguajardo@adosa.com.mx</p>' +
'</td></tr></table>' +
'</td></tr>'.

    /* Tarjeta vendedor  - solo si tiene datos */
    cCuerpoA = cCuerpoA + cTarjetaVendedor.

    /* Tarjeta asignado  - solo si tiene valor */
    cCuerpoA = cCuerpoA + cTarjetaAsignado.

    /* Cierre de contactos + firma + footer */
    cCuerpoA = cCuerpoA +

'</table>' +
'</td></tr>' +

/* FIRMA */
'<tr><td style="padding:22px 40px 24px 40px;border-top:1px solid #f0f0f0;">' +
'<p style="margin:0 0 2px 0;font-family:Arial,sans-serif;font-size:13px;color:#333333;font-weight:bold;">Atentamente,</p>' +
'<p style="margin:0 0 1px 0;font-family:Arial,sans-serif;font-size:13px;color:#555555;">Area de Creditos</p>' +
'<p style="margin:0;font-family:Arial,sans-serif;font-size:12px;color:#888888;">Abastecedora de Oficinas SA de CV</p>' +
'</td></tr>' +

/* FOOTER */
'<tr><td style="background-color:#2c3e50;padding:18px 40px;text-align:center;">' +
'<p style="margin:0 0 4px 0;font-family:Arial,sans-serif;font-size:11px;color:#bdc3c7;font-weight:bold;">ABASTECEDORA DE OFICINAS SA DE CV  - ADOSA</p>' +
'<p style="margin:0 0 5px 0;font-family:Arial,sans-serif;font-size:10px;color:#e74c3c;font-weight:bold;">&#9888; CORREO AUTOMATICO  - NO RESPONDER A ESTE MENSAJE</p>' +
'<p style="margin:0;font-family:Arial,sans-serif;font-size:10px;color:#95a5a6;">Para consultas, escriba directamente a: jguajardo@adosa.com.mx</p>' +
'</td></tr>' +

'</table></td></tr></table>' +
'</body></html>'.

    cContenidoHTML = cContenidoHTML + cCuerpoA.

    /* Guardar copia HTML en /usr3/tmp/ como evidencia del correo enviado */
    ASSIGN
        cNombreArchivo = "vencida_cli_" + STRING(piIdSolicitud) + "_" +
                         STRING(TODAY, "99999999") + "_" +
                         REPLACE(STRING(TIME, "HH:MM:SS"), ":", "") + ".html"
        cRutaHTML      = "/usr3/tmp/" + cNombreArchivo.

    COPY-LOB FROM cContenidoHTML TO FILE cRutaHTML NO-ERROR.
    OS-COMMAND SILENT VALUE("chmod 777 " + cRutaHTML).

    LOG-MANAGER:WRITE-MESSAGE("  HTML guardado: " + cRutaHTML).
    /*
    ASSIGN
        //  cMailCC = "desarrollo10@adosa.com.mx;desarrollo8@adosa.com.mx"
        //  pcCorreoCliente = "desarrollo10@adosa.com.mx;desarrollo8@adosa.com.mx"
          */ 
    RUN programas/correo01_rest.p(
        INPUT  pcCorreoCliente,
        INPUT  "",
        INPUT  cMailCC,
        INPUT  cMailBCC,
        INPUT  "",
        INPUT  "",
        INPUT  cAsunto,
        INPUT  cRutaHTML,      /* ruta del HTML ya guardado en /usr3/tmp/ */
        OUTPUT lCorreoOk).

    LOG-MANAGER:WRITE-MESSAGE(
        SUBSTITUTE(">>> Correo enviado | IdSolicitud=&1 | TO=&2 | CC=&3 | BCC=&4 | FecVenc=&5 | Ok=&6",
        STRING(piIdSolicitud), pcCorreoCliente, cMailCC, cMailBCC,
        cFecVencimiento, STRING(lCorreoOk))
    ).

    CATCH e AS Progress.Lang.Error:
        LOG-MANAGER:WRITE-MESSAGE(
            SUBSTITUTE("ERROR EnviarCorreoClienteVencido: &1 | IdSolicitud=&2",
            e:GetMessage(1), STRING(piIdSolicitud)), "SYSADMIN").
    END CATCH.

END PROCEDURE.
