@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : usuariosmodulo.p
    URL         : /Usuarios/Modulo   
    Purpose     : Consulta usuarios del sistema filtrados por modulo.
           
    Description :
       - GET: Retorna usuarios con Id-Modulo entre 1 y 9.
              Muestra modulo, usuario, nivel, password y, para los usuarios
              que son vendedores (principalmente del modulo Ventas), sus datos
              de vendedor: Id-Vendedor, Id-Inconcert, Activo y Ubicacion de Venta.
              Parametro opcional IdModulo: 0 o ? = todos los modulos.
              Ademas incluye a los Directores (Id-Rol = 2) que no tienen
              modulo asignado; estos se muestran siempre (Modulo = "Director").

    Notes       :
       - Los usuarios con Id-Modulo = 0 son usuarios base sin modulo asignado.
       - Se retornan usuarios con Id-Modulo 1-9 (usuarios del sistema) y los
         Directores (Id-Rol = 2) sin modulo, sin importar el IdModulo solicitado.
       - Mapa de modulos: 1=Sistemas 2=CYC 3=Tesoreria 4=Sucursales
                          5=Ventas 6=CXP 7=Articulos 8=Mercadotecnia 9=Contabilidad
       - Los datos de vendedor se ligan por Usuario.Id-User = Vendedor.Iniciales
         (misma relacion usada en admusuarios.p / poraut.p). Si el usuario no es
         vendedor, esos campos quedan vacios (IdVendedor = "").

    Author(s)   : JASS
    Created     : 2026-04-23
  ----------------------------------------------------------------------*/

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ***************************  Definitions  ************************** */

DEFINE TEMP-TABLE ttUsuarioModulo NO-UNDO
    FIELD IdModulo       AS INTEGER
    FIELD Modulo         AS CHARACTER
    FIELD IdUser         AS CHARACTER
    FIELD NomUsuario     AS CHARACTER
    FIELD Correo         AS CHARACTER
    FIELD Nivel          AS INTEGER
    FIELD Password       AS CHARACTER
    FIELD IdRol          AS INTEGER
    /* --- Datos del vendedor ligado (Vendedor.Iniciales = Usuario.Id-User) -----
       Solo se llenan cuando el usuario es un vendedor (principalmente modulo
       Ventas). IdVendedor vacio = el usuario no tiene vendedor ligado.        */
    FIELD IdVendedor     AS CHARACTER
    FIELD IdInconcert    AS CHARACTER
    FIELD VendedorActivo AS LOGICAL
    FIELD IdUbiVta       AS CHARACTER
    FIELD DescUbiVta     AS CHARACTER
    INDEX idxModNivel IS PRIMARY IdModulo ASCENDING Nivel ASCENDING.

/* FIX Ñ: la BD guarda la Ñ/ñ en CP850 (¥/¤); se normaliza para la salida REST */
FUNCTION FixEnie RETURNS CHARACTER (INPUT pTxt AS CHARACTER):
    RETURN REPLACE(REPLACE(pTxt, CHR(165), CHR(209)),   /* ¥ -> Ñ */
                   CHR(164), CHR(209)).                 /* ¤ -> Ñ */
END FUNCTION.

/* ***************************  Main Block  *************************** */

/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetUsuariosModulo:
    /*------------------------------------------------------------------------------
     Purpose : Consulta usuarios del sistema por modulo.
     Notes   : GET - IdModulo opcional; 0 o ? retorna todos los modulos (1-9).
    ------------------------------------------------------------------------------*/
    DEFINE INPUT  PARAMETER ipIdModulo AS INTEGER   NO-UNDO.
    DEFINE OUTPUT PARAMETER IdError    AS LOGICAL   NO-UNDO.
    DEFINE OUTPUT PARAMETER Respuesta  AS CHARACTER NO-UNDO.
    DEFINE OUTPUT PARAMETER TABLE FOR ttUsuarioModulo.

    DEFINE VARIABLE vModulo AS CHARACTER NO-UNDO.

    EMPTY TEMP-TABLE ttUsuarioModulo.

    IF ipIdModulo = ? THEN ipIdModulo = 0.

    /* Validar rango si viene un modulo especifico */
    IF ipIdModulo <> 0 AND (ipIdModulo < 1 OR ipIdModulo > 11) THEN
    DO:
        ASSIGN
            IdError   = TRUE
            Respuesta = "IdModulo invalido: " + STRING(ipIdModulo)
                      + ". Los modulos validos son del 1 al 11.".
        RETURN.
    END.

    /* Incluye:
       - Usuarios del sistema con Id-Modulo 1-9 (filtrados por ipIdModulo).
       - Directores (Id-Rol = 2) sin modulo asignado (Id-Modulo fuera de 1-9);
         se muestran siempre, sin importar el modulo solicitado. */
    FOR EACH Usuario NO-LOCK
        WHERE ( Usuario.Id-Modulo >= 1
                AND Usuario.Id-Modulo <= 11
                AND (ipIdModulo = 0 OR Usuario.Id-Modulo = ipIdModulo) )
           OR ( Usuario.Id-Rol = 2
                AND NOT (Usuario.Id-Modulo >= 1 AND Usuario.Id-Modulo <= 9) )
        BY Usuario.Id-Modulo
        BY Usuario.Nivel DESCENDING:  

        CASE Usuario.Id-Modulo:
            WHEN 1  THEN vModulo = "Sistemas".
            WHEN 2  THEN vModulo = "Creditos".
            WHEN 3  THEN vModulo = "Tesoreria".
            WHEN 4  THEN vModulo = "Sucursales".
            WHEN 5  THEN vModulo = "Ventas".
            WHEN 6  THEN vModulo = "Cuentas Por Pagar".
            WHEN 7  THEN vModulo = "Articulos".
            WHEN 8  THEN vModulo = "Mercadotecnia".
            WHEN 9  THEN vModulo = "Contabilidad".
            WHEN 10 THEN vModulo = "Planeaci" + CHR(243) + "n de Inventarios".  /* CHR(243) = ó (literal con acento sale mal por el codepage del fuente) */
            WHEN 11 THEN vModulo = "CEDIS".  
            OTHERWISE  vModulo = (IF Usuario.Id-Rol = 2 THEN "Director" ELSE "Otro").
        END CASE.

        CREATE ttUsuarioModulo.
        ASSIGN
            ttUsuarioModulo.IdModulo   = Usuario.Id-Modulo
            ttUsuarioModulo.Modulo     = vModulo
            ttUsuarioModulo.IdUser     = Usuario.Id-User
            ttUsuarioModulo.NomUsuario = FixEnie(Usuario.Nom-Usuario)
            ttUsuarioModulo.Nivel      = Usuario.Nivel
            ttUsuarioModulo.Password   = Usuario.His-Password
            ttUsuarioModulo.IdRol      = Usuario.Id-Rol
            ttUsuarioModulo.Correo     = Usuario.e-mail.

        /* Vendedor ligado al usuario. La relacion en todo el sistema es
           Usuario.Id-User = Vendedor.Iniciales (indice idx-iniciales).
           Se prioriza el vendedor ACTIVO: cuando unas mismas iniciales se
           reutilizan con distinto Id-Vendedor, el registro activo es el
           vigente. Si no existe ninguno activo, se cae al inactivo para no
           perder los datos del vendedor (VendedorActivo reflejara FALSE). */
        FIND FIRST Vendedor WHERE Vendedor.Iniciales = Usuario.Id-User
                              AND Vendedor.Activo = TRUE
             NO-LOCK NO-ERROR.
        IF NOT AVAILABLE Vendedor THEN
            FIND FIRST Vendedor WHERE Vendedor.Iniciales = Usuario.Id-User
                 NO-LOCK NO-ERROR.
        IF AVAILABLE Vendedor THEN
        DO:
            ASSIGN
                ttUsuarioModulo.IdVendedor     = Vendedor.Id-Vendedor
               // ttUsuarioModulo.IdInconcert    = Vendedor.Id-Inconcert 
                ttUsuarioModulo.VendedorActivo = Vendedor.Activo
                ttUsuarioModulo.IdUbiVta       = Vendedor.id-ubivta.

            FIND FIRST UbiVta WHERE UbiVta.id-ubivta = Vendedor.id-ubivta
                 NO-LOCK NO-ERROR.
            IF AVAILABLE UbiVta THEN
                ttUsuarioModulo.DescUbiVta = UbiVta.Descr.
        END.

    END.               

    ASSIGN
        IdError   = FALSE
        Respuesta = "OK".
    RETURN.

    CATCH e AS Progress.Lang.Error:
        ASSIGN
            IdError   = TRUE
            Respuesta = "Error: " + e:GetMessage(1).
    END CATCH.

END PROCEDURE.   
