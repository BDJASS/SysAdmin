@openapi.openedge.export FILE(type="REST", executionMode="singleton", useReturnValue="false", writeDataSetBeforeImage="false").
@progress.service.resource FILE(name="usuario", URI="/usuario", schemaName="", schemaFile="").

/*------------------------------------------------------------------------
    File        : usuario.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Thu Oct 03 08:34:43 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */

{usuario.i}
{usuariolock.i}

/* FIX Ñ: la BD guarda la Ñ/ñ en CP850 (¥/¤); se normaliza para la salida REST */
FUNCTION FixEnie RETURNS CHARACTER (INPUT pTxt AS CHARACTER):
    RETURN REPLACE(REPLACE(pTxt, CHR(165), CHR(209)),   /* ¥ -> Ñ */
                   CHR(164), CHR(209)).                 /* ¤ -> Ñ */
END FUNCTION.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE loginUsuario:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
    DEFINE INPUT  PARAMETER Id-User      AS CHARACTER NO-UNDO.
    DEFINE INPUT  PARAMETER His-Password AS CHARACTER NO-UNDO.
    DEFINE INPUT  PARAMETER IpCliente    AS CHARACTER NO-UNDO.
    DEFINE OUTPUT PARAMETER TABLE FOR ttUsuario.

  
    IF Id-User = "" OR Id-User = ? THEN UNDO, THROW NEW Progress.Lang.AppError("El ID de usuario no se mando o esta en blanco.").
  
  /*  IF SETUSERID(Id-User,"sistema","DICTDB") <> TRUE THEN DO:
        UNDO, THROW NEW Progress.Lang.AppError("El Userid no esta registrado en el sistema.").
    END.
    
    */ 
    ASSIGN His-Password = REPLACE(His-Password,"ñ","�")
           His-Password = REPLACE(His-Password,"�","�")
           His-Password = REPLACE(His-Password,CHR(145),"").
    
    EMPTY TEMP-TABLE ttUsuario.
    FOR FIRST Usuario WHERE Usuario.Id-User = Id-User NO-LOCK:
        IF REPLACE(REPLACE(Usuario.His-Password,"�","�"),"�","�") <> His-Password THEN DO:
            NEXT.
        END.
         
        BUFFER-COPY Usuario TO ttUsuario.    
        ASSIGN ttUsuario.IdUser      = Usuario.Id-User
               ttUsuario.NomUsuario  = FixEnie(Usuario.Nom-Usuario)
               ttUsuario.IdCaja      = Usuario.Id-Caja
               ttUsuario.IdUbicacion = Usuario.Id-Ubicacion
               ttUsuario.TipoUsuario = Usuario.Tipo-Usuario
               ttUsuario.hisPassword = Usuario.his-password
               ttUsuario.IdSup       = Usuario.Id-sup
               ttUsuario.IdCajero    = Usuario.Id-Cajero
               ttUsuario.IdUbivta    = Usuario.id-ubivta
               ttUsuario.Email       = Usuario.e-mail
               ttUsuario.Email2      = Usuario.e-mail2
               ttUsuario.IdSeguro    = Usuario.id-seguro
               ttUsuario.IdClase     = Usuario.Id-ClaseCte
               ttUsuario.IdModulo    = Usuario.Id-Modulo
               ttUsuario.IdRol       = Usuario.Id-Rol.    
               
        IF Usuario.Id-User > "99999" THEN
            FIND FIRST Vendedor WHERE Vendedor.iniciales = Usuario.Id-User
                                  AND Vendedor.activo = TRUE  NO-LOCK NO-ERROR.
        ELSE
            FIND FIRST Vendedor WHERE Vendedor.Id-Vendedor = "0104" 
                                  AND Vendedor.activo = TRUE  NO-LOCK NO-ERROR.
                                  
        IF AVAILABLE Vendedor THEN ASSIGN ttUsuario.IdVendedor = Vendedor.Id-Vendedor.
        
        IF Usuario.Id-Ubicacion = '03A' THEN ASSIGN ttUsuario.FUG = FALSE.
    
        FIND LAST Empleado WHERE empleado.Iniciales = Usuario.Id-User NO-LOCK NO-ERROR.
               
        IF AVAILABLE empleado THEN DO:
           FIND depto WHERE depto.id-depto = empleado.Id-Depto NO-LOCK NO-ERROR.
        END.
               
        ASSIGN  ttUsuario.Depto    = IF AVAILABLE depto THEN Depto.Id-Depto ELSE usuario.depto
                ttUsuario.DeptoDes = IF AVAILABLE depto THEN depto.nombre ELSE usuario.depto.
    
        FIND FIRST Roles WHERE Roles.Id-Rol = Usuario.Id-Rol NO-LOCK NO-ERROR.
        IF AVAILABLE Roles THEN ASSIGN ttUsuario.RolDes = Roles.Descr.
        
        FIND FIRST Modulo WHERE Modulo.Id-Modulo = Usuario.Id-Modulo NO-LOCK NO-ERROR.
        IF AVAILABLE Modulo THEN ASSIGN ttUsuario.ModuloDes = Modulo.Descr.
        
        FIND FIRST ClaseCte WHERE ClaseCte.Id-ClaseCte = Usuario.Id-ClaseCte NO-LOCK NO-ERROR.
        IF AVAILABLE ClaseCte THEN ASSIGN ttUsuario.ClaseCteDes = ClaseCte.Descr.
        
        //ASSIGN ttUsuario.hisPassword = "".
    
        /* IP del cliente (la manda el handler o el front). Respuesta de auditoria = x(30) */
        IF IpCliente = ? THEN IpCliente = "".

        RUN programas/auditoria.p (
            INPUT Id-User,
            INPUT "oeSysAdmin",
            INPUT "Acceso al sistema",
            INPUT "usuario.p",
            INPUT "GET",
            INPUT SUBSTRING("Login exitoso" + (IF IpCliente <> "" THEN " [" + TRIM(IpCliente) + "]" ELSE ""), 1, 30),
            INPUT "/Usuarios",
            INPUT NO   
        ).
        RELEASE ttUsuario.
    END.
    FIND FIRST ttUsuario NO-LOCK NO-ERROR.
    IF NOT AVAILABLE ttUsuario THEN DO:
        RUN programas/auditoria.p (
            INPUT Id-User,
            INPUT "oeSysAdmin",
            INPUT "Acceso al sistema",
            INPUT "usuario.p",
            INPUT "GET",
            INPUT "Password incorrecto o usuario no encontrado",
            INPUT "/Usuarios",
            INPUT YES 
        ).
    END.
END PROCEDURE.
