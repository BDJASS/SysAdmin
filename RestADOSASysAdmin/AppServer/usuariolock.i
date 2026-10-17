/*------------------------------------------------------------------------
    File        : usuariolock.i
    Purpose     : Saber QUIEN tiene bloqueado un registro (como la pantalla de
                  caracter) y armar el mensaje amigable para el REST.
    Como        : Progress expone los locks vivos en las Virtual System Tables:
                    _Lock    -> una fila por lock (RECID + usuario que lo tiene).
                    _Connect -> las conexiones (nombre de usuario, device, PID).
                  Se cruza _Lock._Lock-Usr = _Connect._Connect-Usr.
    Uso         : 1) Incluir al inicio del .p:   {usuariolock.i}
                  2) Antes de intentar el lock, capturar el RECID con un
                     FIND ... NO-LOCK (el registro existe aunque este bloqueado).
                  3) En el branch LOCKED():  pMensaje = MensajeLock(vRecid, "Poliza").
    Funciones   : UsuarioLock(recid)        -> nombre del usuario ("" si no se sabe)
                  MensajeLock(recid, tabla) -> mensaje listo para mostrar
    Notas       : - Las VST se referencian SIN calificador de BD (_Lock/_Connect).
                  - _Lock-RecId es entero; el RECID se puentea con STRING (error 223).
                  - Solo para el camino de error; NO llamar en ciclos calientes.
    Author      : SIS10 - JASS
  ----------------------------------------------------------------------*/

FUNCTION UsuarioLock RETURNS CHARACTER (INPUT pRecId AS RECID):

    DEFINE VARIABLE cUsr AS CHARACTER NO-UNDO INITIAL "".
    DEFINE VARIABLE iRec AS INT64     NO-UNDO.

    ASSIGN iRec = INT64(STRING(pRecId)).   /* RECID no convierte directo a entero (evita error 223) */

    /* Recorre los locks vivos sobre ESE registro. Se excluye el flag "Q"
       (peticion en cola = el que espera); el dueño trae "X" o "S". */
    FOR EACH _Lock NO-LOCK
        WHERE _Lock._Lock-RecId =  iRec
        AND   _Lock._Lock-Flags <> ""
        AND   INDEX(_Lock._Lock-Flags, "Q") = 0:

        ASSIGN cUsr = TRIM(_Lock._Lock-Name).

        IF cUsr = "" OR cUsr = ? THEN
        DO:
            FIND FIRST _Connect NO-LOCK
                WHERE _Connect._Connect-Usr = _Lock._Lock-Usr NO-ERROR.
            IF AVAILABLE _Connect THEN cUsr = TRIM(_Connect._Connect-Name).
        END.

        IF cUsr <> "" AND cUsr <> ? THEN LEAVE.
    END.

    RETURN (IF cUsr = ? THEN "" ELSE cUsr).

END FUNCTION.

FUNCTION MensajeLock RETURNS CHARACTER (INPUT pRecId AS RECID, INPUT pTabla AS CHARACTER):

    DEFINE VARIABLE cU AS CHARACTER NO-UNDO.
    ASSIGN cU = UsuarioLock(pRecId).

    RETURN (IF cU <> ""
              THEN "El usuario " + cU + " tiene bloqueada la tabla " + pTabla
              ELSE "La tabla " + pTabla + " esta bloqueada por otro usuario")
         + " en este momento. Espere unos segundos y vuelva a intentar.".

END FUNCTION.

FUNCTION DeviceConexion RETURNS CHARACTER ():
    /*------------------------------------------------------------------------
      Purpose : Device de la conexion ACTUAL a la BD (el mismo dato que ve
                la pantalla de caracter en bloqueos: "pts/N", "tty", etc.).
                _MyConnection -> _Connect-Usr de mi propia conexion.
      Notes   : En el agente PASOE es el device del PROCESO del agente (no de
                la PC del usuario final); en caracter es el terminal real.
                Si el device viene vacio regresa "PID:<n>" para identificar
                al menos el proceso. Solo para auditoria; "" si no se sabe.
    ------------------------------------------------------------------------*/
    DEFINE VARIABLE cDev AS CHARACTER NO-UNDO INITIAL "".

    FIND FIRST _MyConnection NO-LOCK NO-ERROR.
    IF NOT AVAILABLE _MyConnection THEN RETURN "".

    FIND FIRST _Connect NO-LOCK
        WHERE _Connect._Connect-Usr = _MyConnection._MyConn-UserId NO-ERROR.
    IF NOT AVAILABLE _Connect THEN RETURN "".

    ASSIGN cDev = TRIM(_Connect._Connect-Device).
    IF cDev = "" OR cDev = ? THEN
        ASSIGN cDev = "PID:" + STRING(_Connect._Connect-Pid).

    RETURN cDev.

END FUNCTION.
