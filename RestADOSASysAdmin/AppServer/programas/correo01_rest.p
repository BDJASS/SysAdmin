/*
    Programa    : correo01_rest.p
    Funcion     : Envio de correo HTML directo para servicios REST AppServer.
                  Construye el .eml con headers CHARACTER via OUTPUT TO y
                  anexa el cuerpo HTML (ya en disco) via OS-COMMAND cat.
                  Envia via curl smtp://192.0.1.2:25 (mismo relay que smtpmail.p)
                  sin PAUSE ni MTA intermedio — entrega inmediata.
                  Sin ninguna variable LONGCHAR — evita error 11382 del AppServer.
    Autor       : SIS10 - JASS
    Fecha       : 21 May 2026

    Parametros:
        pcEmailTo   Destinatarios TO  (separados por , o ;)
        pcReplyTo   Reply-To opcional, formato "email@d.com;Nombre"
        pcEmailCC   Con Copia (separados por , o ;)
        pcEmailBCC  Con Copia Oculta / CCO (separados por , o ;)
        pcAttach    Nombres de archivo para mostrar en el correo,
                    separados por coma. Ej: "Reporte.pdf,Foto.jpg"
        pcFiles     Rutas completas de los archivos a adjuntar,
                    separadas por coma. Ej: "/usr3/tmp/rep.pdf,/usr3/tmp/f.jpg"
        pcAsunto    Asunto del correo
        pcCuerpo    Ruta completa del archivo HTML en disco.
                    Ej: "/usr3/tmp/correo_123.html"
                    El programa lo anexa al .eml via cat sin leerlo en memoria.
        plOk        TRUE si sendmail acepto el mensaje sin error

    Notas:
        FROM siempre sale de zcorreo@adosa.com.mx (Usuario id-user='CORREO').
        Los adjuntos se codifican en base64 via CLI 'base64' y se agregan via cat.
        Sin variables LONGCHAR en este programa (evita error AppServer 11382).

    Uso tipico (sin adjuntos):
        RUN programas/correo01_rest.p (
            INPUT  "cliente@empresa.com",
            INPUT  "vendedor@adosa.com.mx;Juan Perez",
            INPUT  "creditos@adosa.com.mx",
            INPUT  "desarrollo10@adosa.com.mx",
            INPUT  "",
            INPUT  "",
            INPUT  l-asunto,
            INPUT  cRutaArchivoHTML,
            OUTPUT plOk).
*/

BLOCK-LEVEL ON ERROR UNDO, THROW.

DEF INPUT  PARAMETER pcEmailTo   AS CHARACTER NO-UNDO.
DEF INPUT  PARAMETER pcReplyTo   AS CHARACTER NO-UNDO.
DEF INPUT  PARAMETER pcEmailCC   AS CHARACTER NO-UNDO.
DEF INPUT  PARAMETER pcEmailBCC  AS CHARACTER NO-UNDO.
DEF INPUT  PARAMETER pcAttach    AS CHARACTER NO-UNDO.
DEF INPUT  PARAMETER pcFiles     AS CHARACTER NO-UNDO.
DEF INPUT  PARAMETER pcAsunto    AS CHARACTER NO-UNDO.
DEF INPUT  PARAMETER pcCuerpo    AS CHARACTER NO-UNDO.  /* Ruta del HTML en disco */
DEF OUTPUT PARAMETER plOk        AS LOGICAL   NO-UNDO INIT FALSE.

DEF VAR cFromEmail  AS CHARACTER NO-UNDO.
DEF VAR cFrom       AS CHARACTER NO-UNDO.
DEF VAR cReplyTo    AS CHARACTER NO-UNDO.
DEF VAR cTo         AS CHARACTER NO-UNDO.
DEF VAR cCC         AS CHARACTER NO-UNDO.
DEF VAR cBCC        AS CHARACTER NO-UNDO.
DEF VAR cArchivo    AS CHARACTER NO-UNDO.
DEF VAR cBoundary   AS CHARACTER NO-UNDO.
DEF VAR cLocalFile  AS CHARACTER NO-UNDO.
DEF VAR cAttachName AS CHARACTER NO-UNDO.
DEF VAR cMimeType   AS CHARACTER NO-UNDO.
DEF VAR cB64File    AS CHARACTER NO-UNDO.
DEF VAR cTmpFile    AS CHARACTER NO-UNDO.
DEF VAR iFile       AS INTEGER   NO-UNDO.
DEF VAR lTieneAdj   AS LOGICAL   NO-UNDO.
DEF VAR cMes        AS CHARACTER NO-UNDO
    INIT "Jan,Feb,Mar,Apr,May,Jun,Jul,Aug,Sep,Oct,Nov,Dec".

/* ------------------------------------------------------------------ */
/* 1. FROM — siempre el usuario CORREO (zcorreo@adosa.com.mx)         */
/* ------------------------------------------------------------------ */
FIND Usuario WHERE Usuario.id-user = "CORREO" NO-LOCK NO-ERROR.
IF AVAILABLE Usuario THEN
    ASSIGN
        cFromEmail = TRIM(Usuario.e-mail)
        cFrom      = TRIM(Usuario.nom-usuario) + " <" + cFromEmail + ">".
ELSE
    ASSIGN
        cFromEmail = "zcorreo@adosa.com.mx"
        cFrom      = "zcorreo@adosa.com.mx".

/* ------------------------------------------------------------------ */
/* 2. Validar minimos                                                  */
/* ------------------------------------------------------------------ */
IF pcEmailTo = "" OR pcEmailTo = ? THEN RETURN.
IF pcCuerpo  = "" OR pcCuerpo  = ? THEN RETURN.

/* ------------------------------------------------------------------ */
/* 3. Reply-To — formato "email@d.com" o "email@d.com;Nombre"         */
/* ------------------------------------------------------------------ */
IF pcReplyTo <> "" AND pcReplyTo <> ? THEN DO:
    IF NUM-ENTRIES(TRIM(pcReplyTo), ";") > 1 THEN
        cReplyTo = TRIM(ENTRY(2, TRIM(pcReplyTo), ";")) + " <"
                   + TRIM(ENTRY(1, TRIM(pcReplyTo), ";")) + ">".
    ELSE
        cReplyTo = TRIM(pcReplyTo).
END.

/* ------------------------------------------------------------------ */
/* 4. Normalizar listas de destinatarios (; -> ,)                     */
/* ------------------------------------------------------------------ */
ASSIGN
    cTo  = REPLACE(REPLACE(TRIM(pcEmailTo,  " ,;"), ";", ","), ",,", ",")
    cCC  = IF (pcEmailCC  = ? OR TRIM(pcEmailCC)  = "") THEN ""
           ELSE REPLACE(REPLACE(TRIM(pcEmailCC,  " ,;"), ";", ","), ",,", ",")
    cBCC = IF (pcEmailBCC = ? OR TRIM(pcEmailBCC) = "") THEN ""
           ELSE REPLACE(REPLACE(TRIM(pcEmailBCC, " ,;"), ";", ","), ",,", ",").

/* ------------------------------------------------------------------ */
/* 5. Detectar adjuntos y armar boundary unico                        */
/* ------------------------------------------------------------------ */
lTieneAdj = (pcFiles <> "" AND pcFiles <> ? AND TRIM(pcFiles) <> "").

IF lTieneAdj THEN
    cBoundary = "ADO_" + STRING(TODAY,"99999999")
                + STRING(TIME) + STRING(RANDOM(1,9999),"9999").

/* ------------------------------------------------------------------ */
/* 6. Nombre unico del .eml temporal                                  */
/* ------------------------------------------------------------------ */
cArchivo = "/usr3/tmp/rst_"
           + STRING(TODAY,"99999999") + "_"
           + STRING(TIME)            + "_"
           + STRING(RANDOM(1,99999),"99999") + ".eml".

/* ------------------------------------------------------------------ */
/* 7. Headers RFC 2822 + encabezados MIME via OUTPUT TO (CHARACTER)   */
/*    Sin ninguna variable LONGCHAR — evita error 11382               */
/* ------------------------------------------------------------------ */
OUTPUT TO VALUE(cArchivo) NO-CONVERT.

PUT UNFORMATTED "From: "    + cFrom SKIP.
PUT UNFORMATTED "To: "      + cTo   SKIP.
IF cCC      <> "" THEN PUT UNFORMATTED "Cc: "       + cCC      SKIP.
/* Bcc NO va en los headers del .eml — solo viaja en el envelope SMTP (--mail-rcpt) */
IF cReplyTo <> "" THEN PUT UNFORMATTED "Reply-To: " + cReplyTo SKIP.

PUT UNFORMATTED
    "Subject: " + (IF pcAsunto = ? THEN "" ELSE pcAsunto)         SKIP
    "Date: "    + STRING(DAY(TODAY)) + " "
                + ENTRY(MONTH(TODAY), cMes) + " "
                + STRING(YEAR(TODAY),"9999") + " "
                + STRING(TIME,"hh:mm:ss") + " -0600"              SKIP
    "MIME-Version: 1.0"                                           SKIP.

IF lTieneAdj THEN
    PUT UNFORMATTED
        "Content-Type: multipart/mixed; boundary="
            + CHR(34) + cBoundary + CHR(34)                       SKIP
        ""                                                        SKIP
        "--" + cBoundary                                          SKIP.

PUT UNFORMATTED
    "Content-Type: text/html; charset=iso-8859-1"                 SKIP
    "Content-Transfer-Encoding: 7bit"                             SKIP
    ""                                                            SKIP.

OUTPUT CLOSE.

/* ------------------------------------------------------------------ */
/* 8. Cuerpo HTML: anexar desde disco via cat (sin leer en memoria)   */
/* ------------------------------------------------------------------ */
OS-COMMAND SILENT VALUE(
    "cat "   + CHR(34) + pcCuerpo + CHR(34) +
    " >> "   + CHR(34) + cArchivo + CHR(34)).

/* Salto de linea post-body */
OS-COMMAND SILENT VALUE(
    "echo >> " + CHR(34) + cArchivo + CHR(34)).

/* ------------------------------------------------------------------ */
/* 9. Partes de adjuntos (solo si aplica)                             */
/* ------------------------------------------------------------------ */
IF lTieneAdj THEN
DO iFile = 1 TO NUM-ENTRIES(pcFiles):
    cLocalFile = TRIM(ENTRY(iFile, pcFiles)).

    /* Nombre visible del adjunto */
    IF pcAttach <> "" AND pcAttach <> ?
    AND NUM-ENTRIES(pcAttach) >= iFile THEN
        cAttachName = TRIM(ENTRY(iFile, pcAttach)).
    ELSE
        cAttachName = ENTRY(NUM-ENTRIES(cLocalFile, "/"), cLocalFile, "/").

    /* Content-Type segun extension */
    CASE LC(ENTRY(NUM-ENTRIES(cAttachName, "."), cAttachName, ".")):
        WHEN "pdf"  THEN cMimeType = "application/pdf".
        WHEN "xlsx" THEN cMimeType = "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet".
        WHEN "xls"  THEN cMimeType = "application/vnd.ms-excel".
        WHEN "docx" THEN cMimeType = "application/vnd.openxmlformats-officedocument.wordprocessingml.document".
        WHEN "doc"  THEN cMimeType = "application/msword".
        WHEN "csv"  THEN cMimeType = "text/csv".
        WHEN "txt"  THEN cMimeType = "text/plain".
        WHEN "png"  THEN cMimeType = "image/png".
        WHEN "jpg"  THEN cMimeType = "image/jpeg".
        WHEN "jpeg" THEN cMimeType = "image/jpeg".
        OTHERWISE        cMimeType = "application/octet-stream".
    END CASE.

    /* Codificar en base64 via CLI */
    cB64File = "/usr3/tmp/rst_b64_" + STRING(ETIME) + "_" + STRING(iFile) + ".tmp".
    OS-COMMAND SILENT VALUE(
        "base64 " + CHR(34) + cLocalFile + CHR(34) +
        " > "     + CHR(34) + cB64File   + CHR(34)).

    /* Headers del adjunto en archivo temporal, luego cat al .eml */
    cTmpFile = "/usr3/tmp/rst_ah_" + STRING(ETIME) + "_" + STRING(iFile) + ".tmp".
    OUTPUT TO VALUE(cTmpFile) NO-CONVERT.
    PUT UNFORMATTED
        ""                                                                          SKIP
        "--" + cBoundary                                                            SKIP
        "Content-Type: " + cMimeType
            + "; name=" + CHR(34) + cAttachName + CHR(34)                          SKIP
        "Content-Transfer-Encoding: base64"                                         SKIP
        "Content-Disposition: attachment; filename=" + CHR(34) + cAttachName + CHR(34) SKIP
        ""                                                                          SKIP.
    OUTPUT CLOSE.

    OS-COMMAND SILENT VALUE(
        "cat " + CHR(34) + cTmpFile + CHR(34) +
        " >> " + CHR(34) + cArchivo + CHR(34)).
    OS-DELETE VALUE(cTmpFile) NO-ERROR.

    /* Contenido base64: cat directo desde archivo temporal */
    OS-COMMAND SILENT VALUE(
        "cat " + CHR(34) + cB64File + CHR(34) +
        " >> " + CHR(34) + cArchivo + CHR(34)).
    OS-DELETE VALUE(cB64File) NO-ERROR.
END.

/* Cierre multipart */
IF lTieneAdj THEN DO:
    cTmpFile = "/usr3/tmp/rst_cl_" + STRING(ETIME) + ".tmp".
    OUTPUT TO VALUE(cTmpFile) NO-CONVERT.
    PUT UNFORMATTED "" SKIP "--" + cBoundary + "--" SKIP.
    OUTPUT CLOSE.
    OS-COMMAND SILENT VALUE(
        "cat " + CHR(34) + cTmpFile + CHR(34) +
        " >> " + CHR(34) + cArchivo + CHR(34)).
    OS-DELETE VALUE(cTmpFile) NO-ERROR.
END.

/* ------------------------------------------------------------------ */
/* 10. Enviar via curl smtp://192.0.1.2:25                           */
/*     Mismo relay que smtpmail.p — socket TCP directo, sin PAUSE.   */
/*     Los destinatarios van en --mail-rcpt (envelope SMTP).         */
/*     BCC se entrega sin aparecer en los headers del mensaje.       */
/* ------------------------------------------------------------------ */
DEF VAR cRcptArgs AS CHARACTER NO-UNDO.
DEF VAR cSmLog    AS CHARACTER NO-UNDO.
DEF VAR iSmError  AS INTEGER   NO-UNDO.
DEF VAR iR        AS INTEGER   NO-UNDO.

/* Construir --mail-rcpt para cada destinatario TO + CC + BCC */
DO iR = 1 TO NUM-ENTRIES(cTo):
    IF TRIM(ENTRY(iR, cTo)) <> "" THEN
        cRcptArgs = cRcptArgs +
                    " --mail-rcpt " + CHR(34) + TRIM(ENTRY(iR, cTo)) + CHR(34).
END.
IF cCC <> "" THEN
DO iR = 1 TO NUM-ENTRIES(cCC):
    IF TRIM(ENTRY(iR, cCC)) <> "" THEN
        cRcptArgs = cRcptArgs +
                    " --mail-rcpt " + CHR(34) + TRIM(ENTRY(iR, cCC)) + CHR(34).
END.
IF cBCC <> "" THEN
DO iR = 1 TO NUM-ENTRIES(cBCC):
    IF TRIM(ENTRY(iR, cBCC)) <> "" THEN
        cRcptArgs = cRcptArgs +
                    " --mail-rcpt " + CHR(34) + TRIM(ENTRY(iR, cBCC)) + CHR(34).
END.

cSmLog = "/usr3/tmp/sm_log_" + STRING(TODAY,"99999999")
         + "_" + STRING(TIME) + "_" + STRING(RANDOM(1,9999),"9999") + ".txt".

OS-COMMAND SILENT VALUE(
    "curl --silent" +
    " --url smtp://192.0.1.2:25" +
    " --mail-from " + CHR(34) + cFromEmail + CHR(34) +
    cRcptArgs +
    " --upload-file " + CHR(34) + cArchivo + CHR(34) +
    " >> " + CHR(34) + cSmLog + CHR(34) + " 2>&1").
iSmError = OS-ERROR.
plOk     = (iSmError = 0).

LOG-MANAGER:WRITE-MESSAGE(
    SUBSTITUTE("correo01_rest | eml=&1 | smlog=&2 | OS-ERROR=&3 | plOk=&4",
    cArchivo, cSmLog, STRING(iSmError), STRING(plOk))).

/* ------------------------------------------------------------------ */
/* 11. Eliminar el .eml temporal                                      */
/*     (smlog queda en /usr3/tmp/ para revision — purgar manualmente) */
/* ------------------------------------------------------------------ */
OS-DELETE VALUE(cArchivo) NO-ERROR.
