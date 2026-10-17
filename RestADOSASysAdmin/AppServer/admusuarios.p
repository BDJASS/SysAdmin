@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").
/*------------------------------------------------------------------------
    File        : admusuarios.p
    Purpose     :

    Syntax      :

    Description :

    Author(s)   : sis10
    Created     : Mon Oct 14 14:14:57 CST 2024         
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */

/* Definicion de ttUsuario copiada directamente aqui (antes en usuario.i)
   para no impactar otros programas que utilizan ese include compartido. */
DEFINE TEMP-TABLE ttUsuario BEFORE-TABLE bttUsuario
    FIELD IdUser AS CHARACTER
    FIELD NomUsuario AS CHARACTER
    FIELD IdCaja AS CHARACTER
    FIELD IdUbicacion AS CHARACTER
    FIELD TipoUsuario AS CHARACTER
    FIELD hisPassword AS CHARACTER
    FIELD IdFuncion AS CHARACTER
    FIELD Sistemas AS LOGICAL INITIAL "no"
    FIELD Facultado AS LOGICAL INITIAL "no"
    FIELD Foraneo AS LOGICAL INITIAL "no"
    FIELD Clave AS INTEGER INITIAL "0"
    FIELD Nivel AS INTEGER INITIAL "0"
    FIELD Firma AS CHARACTER
    FIELD Depto AS CHARACTER
    FIELD DeptoDes AS CHARACTER
    FIELD Telefono AS CHARACTER
    FIELD NumMenu AS INTEGER INITIAL "0"
    FIELD IdSup AS INTEGER INITIAL "0"
    FIELD IdCajero AS INTEGER INITIAL "0"
    FIELD IdUbivta AS CHARACTER
    FIELD Email AS CHARACTER
    FIELD Email2 AS CHARACTER
    FIELD IdSeguro AS CHARACTER
    FIELD IdVendedor AS CHARACTER
    FIELD FUG AS LOGICAL INITIAL "YES"
    FIELD IdModulo AS INTEGER
    FIELD ModuloDes AS CHARACTER
    FIELD IdRol AS INTEGER
    FIELD RolDes AS CHARACTER
    FIELD IdClaseCte AS INTEGER
    FIELD ClaseCteDes AS CHARACTER
    FIELD FecReg AS DATE
    INDEX Idx-Clave IS  UNIQUE  Clave  ASCENDING
    INDEX idx-menuser  NumMenu  ASCENDING  IdUser  ASCENDING
    INDEX idx-user-pas IS  PRIMARY  UNIQUE  IdUser  ASCENDING  hispassword  ASCENDING.

DEFINE DATASET dsUsuario FOR ttUsuario.

/* Temp-table para el nuevo tab de "Parametros Vinculados" en
   GestionUsuariosAdministracion.razor: parametrizaciones (tabla URL)
   ligadas a un usuario por URL.Valor = Usuario.Id-User. Solo lectura. */
DEFINE TEMP-TABLE ttParametrosUsuario
    FIELD IdURL     AS INTEGER
    FIELD Parametro AS CHARACTER
    FIELD Descr     AS CHARACTER
    FIELD Valor     AS CHARACTER.

DEFINE DATASET dsParametrosUsuario FOR ttParametrosUsuario.

/* FIX Ñ: la BD guarda la Ñ/ñ en CP850 (¥/¤); se normaliza para la salida REST */
FUNCTION FixEnie RETURNS CHARACTER (INPUT pTxt AS CHARACTER):
    RETURN REPLACE(REPLACE(pTxt, CHR(165), CHR(209)),   /* ¥ -> Ñ */
                   CHR(164), CHR(209)).                 /* ¤ -> Ñ */
END FUNCTION.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteUsuarios:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdUser AS CHARACTER NO-UNDO.

/*
DO TRANSACTION:
    FIND FIRST Usuario WHERE Usuario.Id-User = IdUser EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE Usuario THEN DO:
        DELETE Usuario.
    END.
END.

*/  
END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE LlenaUsuario:
    /*------------------------------------------------------------------------------
     Purpose:
     Notes:
    ------------------------------------------------------------------------------*/
    DEFINE INPUT PARAMETER IdUser AS CHARACTER NO-UNDO.
    DEFINE OUTPUT PARAMETER TABLE FOR ttUsuario.
    EMPTY TEMP-TABLE ttUsuario.
    FOR EACH Usuario WHERE (IF IdUser <> ? AND IdUser <> "" THEN Usuario.Id-User = IdUser ELSE TRUE) NO-LOCK:
        CREATE ttUsuario.
        BUFFER-COPY Usuario TO ttUsuario.
        ASSIGN
            ttUsuario.IdUser      = Usuario.Id-User
            ttUsuario.NomUsuario  = FixEnie(Usuario.Nom-Usuario)
            ttUsuario.IdCaja     = Usuario.Id-caja
            ttUsuario.IdUbicacion = Usuario.id-ubicacion
            ttUsuario.TipoUsuario = Usuario.Tipo-Usuario
            ttUsuario.hisPassword = Usuario.his-password
            ttUsuario.IdFuncion   = Usuario.id_funcion
            ttUsuario.Sistemas    = Usuario.sistemas
            ttUsuario.Facultado   = Usuario.Facultado
            ttUsuario.Foraneo     = Usuario.Foraneo
            ttUsuario.Clave       = Usuario.Clave
            ttUsuario.Nivel       = Usuario.Nivel
            ttUsuario.Firma       = Usuario.Firma
            ttUsuario.Telefono    = Usuario.Telefono
            ttUsuario.NumMenu     = Usuario.nummenu
            ttUsuario.IdSup       = Usuario.id-sup
            ttUsuario.IdCajero    = Usuario.Id-Cajero
            ttUsuario.IdUbivta    = Usuario.id-ubivta
            ttUsuario.Email       = Usuario.e-mail
            ttUsuario.Email2      = Usuario.e-mail2
            ttUsuario.IdSeguro    = Usuario.id-seguro
            ttUsuario.IdModulo    = Usuario.Id-Modulo
            ttUsuario.IdRol       = Usuario.Id-Rol
            ttUsuario.IdClaseCte  = Usuario.Id-ClaseCte
            ttUsuario.FecReg      = Usuario.FecReg.

        IF Usuario.Id-User > "99999" THEN
            FIND FIRST Vendedor WHERE Vendedor.iniciales = Usuario.Id-User
                        AND   Vendedor.activo    = TRUE  NO-LOCK NO-ERROR.

        ELSE
            FIND FIRST Vendedor WHERE Vendedor.Id-Vendedor = "0104"
                        AND   Vendedor.activo    = TRUE  NO-LOCK NO-ERROR.

        IF AVAILABLE Vendedor THEN ASSIGN ttUsuario.IdVendedor = Vendedor.Id-Vendedor.

        IF Usuario.Id-Ubicacion = '03A' THEN ASSIGN ttUsuario.FUG = FALSE.

        FIND LAST Empleado WHERE empleado.Iniciales = Usuario.Id-User NO-LOCK NO-ERROR.

       IF AVAILABLE empleado THEN DO:
           FIND depto WHERE depto.id-depto = empleado.Id-Depto NO-LOCK NO-ERROR.
       END.

       ASSIGN  ttUsuario.Depto = IF AVAILABLE depto THEN Depto.Id-Depto ELSE usuario.depto
               ttUsuario.DeptoDes = IF AVAILABLE depto THEN depto.nombre ELSE usuario.depto.

        FIND FIRST Roles WHERE Roles.Id-Rol = Usuario.Id-Rol NO-LOCK NO-ERROR.
        IF AVAILABLE Roles THEN ASSIGN ttUsuario.RolDes = Roles.Descr.

        FIND FIRST Modulo WHERE Modulo.Id-Modulo = Usuario.Id-Modulo NO-LOCK NO-ERROR.
        IF AVAILABLE Modulo THEN ASSIGN ttUsuario.ModuloDes = Modulo.Descr.

        FIND FIRST ClaseCte WHERE ClaseCte.Id-ClaseCte = Usuario.Id-ClaseCte NO-LOCK NO-ERROR.
        IF AVAILABLE ClaseCte THEN ASSIGN ttUsuario.ClaseCteDes = ClaseCte.Descr.

        RELEASE ttUsuario.
    END.
/*Comentario de prueba*/
END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostUsuarios:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttUsuario.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DO TRANSACTION:

            CREATE Usuario.
            BUFFER-COPY ttUsuario TO Usuario.

            ASSIGN
                Usuario.Id-User   = ttUsuario.IdUser
                Usuario.Nom-Usuario = ttUsuario.NomUsuario
                Usuario.Id-caja = ttUsuario.IdCaja
                Usuario.id-ubicacion = ttUsuario.IdUbicacion
                Usuario.Tipo-Usuario = ttUsuario.TipoUsuario
                Usuario.his-password = ttUsuario.hisPassword
                Usuario.id_funcion = ttUsuario.IdFuncion
                Usuario.sistemas = ttUsuario.Sistemas
                Usuario.Facultado = ttUsuario.Facultado
                Usuario.Foraneo = ttUsuario.Foraneo
                Usuario.Clave = ttUsuario.Clave
                Usuario.Nivel = ttUsuario.Nivel
                Usuario.Firma = ttUsuario.Firma
                Usuario.Telefono = ttUsuario.Telefono
                Usuario.nummenu = ttUsuario.NumMenu
                Usuario.id-sup = ttUsuario.IdSup
                Usuario.Id-Cajero = ttUsuario.IdCajero
                Usuario.id-ubivta = ttUsuario.IdUbivta
                Usuario.e-mail      = ttUsuario.Email
                Usuario.e-mail2      = ttUsuario.Email2
                Usuario.id-seguro = ttUsuario.IdSeguro
                Usuario.Id-Modulo = ttUsuario.IdModulo
                Usuario.Id-Rol = ttUsuario.IdRol
                Usuario.Id-ClaseCte = ttUsuario.IdClaseCte
                Usuario.FecReg = TODAY.


    END.

    RELEASE Usuario.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutUsuarios:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttUsuario.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttUsuario NO-LOCK NO-ERROR.

IF AVAILABLE ttUsuario THEN DO:
        FIND Usuario WHERE Usuario.Id-USer = ttUsuario.IdUser EXCLUSIVE-LOCK NO-ERROR.
        BUFFER-COPY ttUsuario TO Usuario.
        ASSIGN
            Usuario.Id-User   = ttUsuario.IdUser
                Usuario.Nom-Usuario = ttUsuario.NomUsuario
                Usuario.Id-caja = ttUsuario.IdCaja
                Usuario.id-ubicacion = ttUsuario.IdUbicacion
                Usuario.Tipo-Usuario = ttUsuario.TipoUsuario
                Usuario.his-password = ttUsuario.hisPassword
                Usuario.id_funcion = ttUsuario.IdFuncion
                Usuario.sistemas = ttUsuario.Sistemas
                Usuario.Facultado = ttUsuario.Facultado
                Usuario.Foraneo = ttUsuario.Foraneo
                Usuario.Clave = ttUsuario.Clave
                Usuario.Nivel = ttUsuario.Nivel
                Usuario.Firma = ttUsuario.Firma
                Usuario.Telefono = ttUsuario.Telefono
                Usuario.nummenu = ttUsuario.NumMenu
                Usuario.id-sup = ttUsuario.IdSup
                Usuario.Id-Cajero = ttUsuario.IdCajero
                Usuario.id-ubivta = ttUsuario.IdUbivta
                Usuario.e-mail      = ttUsuario.Email
                Usuario.e-mail2      = ttUsuario.Email2
                Usuario.id-seguro = ttUsuario.IdSeguro
                Usuario.Id-Modulo = ttUsuario.IdModulo
                Usuario.Id-Rol = ttUsuario.IdRol
                Usuario.Id-ClaseCte = ttUsuario.IdClaseCte.

    END.

    RELEASE Usuario.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE LlenaParametrosUsuario:
    /*------------------------------------------------------------------------------
     Purpose: Regresa los registros de la tabla URL (parametrizaciones) cuyo
              campo Valor incluye al IdUser recibido. URL.Valor no es un valor
              unico: es una lista separada por comas (ej. "gee,elf,franc"), asi
              que la busqueda es por coincidencia de IdUser como uno de los
              elementos de esa lista (CAN-DO), no por igualdad exacta del campo
              completo. Solo lectura: se usa en el tab "Parametros Vinculados"
              de Usuarios para saber a que parametros esta ligado un usuario
              (por si se quiere replicar la misma configuracion en otro
              usuario). La edicion de este catalogo se hace desde el modulo de
              Catalogos (tabla URL), no desde aqui.
     Notes:
    ------------------------------------------------------------------------------*/
    DEFINE INPUT PARAMETER IdUser AS CHARACTER NO-UNDO.
    DEFINE OUTPUT PARAMETER TABLE FOR ttParametrosUsuario.
    EMPTY TEMP-TABLE ttParametrosUsuario.

    IF IdUser = ? OR IdUser = "" THEN RETURN.

    FOR EACH URL NO-LOCK WHERE CAN-DO(URL.Valor, IdUser):
        CREATE ttParametrosUsuario.
        ASSIGN
            ttParametrosUsuario.IdURL     = URL.Id-URL
            ttParametrosUsuario.Parametro = URL.Parametro
            ttParametrosUsuario.Descr     = URL.Descr
            ttParametrosUsuario.Valor     = URL.Valor.
        RELEASE ttParametrosUsuario.
    END.
END PROCEDURE.
