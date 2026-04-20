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

{usuario.i}

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteUsuarios:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdUser AS CHARACTER NO-UNDO.

DO TRANSACTION:
    FIND FIRST Usuario WHERE Usuario.Id-User = IdUser EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE Usuario THEN DO:
        DELETE Usuario.
    END.
END.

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
            ttUsuario.NomUsuario  = Usuario.Nom-Usuario
            ttUsuario.IdCaja      = Usuario.Id-caja
            ttUsuario.IdUbicacion = Usuario.id-ubicacion
            ttUsuario.TipoUsuario = Usuario.Tipo-Usuario
            ttUsuario.IdFuncion   = Usuario.id_funcion
            ttUsuario.IdSup       = Usuario.id-sup
            ttUsuario.IdCajero    = Usuario.Id-Cajero
            ttUsuario.IdUbivta    = Usuario.id-ubivta
            ttUsuario.Email       = Usuario.e-mail
            ttUsuario.Email2      = Usuario.e-mail2
            ttUsuario.IdSeguro    = Usuario.id-seguro
            ttUsuario.IdModulo    = Usuario.Id-Modulo            
            ttUsuario.IdRol       = Usuario.Id-Rol
            ttUsuario.IdClaseCte  = Usuario.Id-ClaseCte.          
       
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
                Usuario.id_funcion = ttUsuario.IdFuncion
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
                Usuario.id_funcion = ttUsuario.IdFuncion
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

