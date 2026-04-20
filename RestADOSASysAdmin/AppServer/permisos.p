@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : permisos.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Fri Nov 08 17:24:59 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttPermisos BEFORE-TABLE bttPermisos
FIELD IdPermiso AS INTEGER
FIELD IdFuncionalidad AS INTEGER
FIELD DescrFunc AS CHARACTER
FIELD Ruta AS CHARACTER
FIELD Lectura AS LOGICAL
FIELD Escritura AS LOGICAL
FIELD IdUser AS CHARACTER
FIELD IdGrupoFunc AS INTEGER. 

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeletePermisos:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdUser AS CHARACTER NO-UNDO.

DO TRANSACTION:
    
    FOR EACH Permisos WHERE (IF IdUser <> ? AND IdUser <> "" THEN Permisos.Id-User = IdUser ELSE TRUE) NO-LOCK:
        DELETE Permisos.
    END.
    
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetPermisos:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdUser AS CHARACTER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttPermisos.

  EMPTY TEMP-TABLE ttPermisos.
  FOR EACH Permisos WHERE (IF IdUser <> ? AND IdUser <> "" THEN Permisos.Id-User = IdUser ELSE TRUE) NO-LOCK:
    CREATE ttPermisos.    
 
    ASSIGN ttPermisos.IdPermiso = Permisos.id-permiso
           ttPermisos.IdFuncionalidad = Permisos.Id-Funcionalidad
           ttPermisos.IdUser = Permisos.Id-User
           ttPermisos.Lectura = Permisos.Lectura
           ttPermisos.Escritura = Permisos.Escritura.
           
    FIND FIRST Funcionalidad WHERE Funcionalidad.Id-Funcionalidad = Permisos.Id-Funcionalidad NO-LOCK NO-ERROR.       
           
    IF AVAILABLE Funcionalidad THEN DO: 
            ASSIGN ttPermisos.DescrFunc = Funcionalidad.Descr
                   ttPermisos.IdGrupoFunc = Funcionalidad.Id-GrupoFunc
                   ttPermisos.Ruta = Funcionalidad.URL.
    END.
    RELEASE ttPermisos.
  END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostPermisos:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttPermisos.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfPermisos FOR Permisos.
    FIND FIRST ttPermisos EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttPermisos THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfPermisos WHERE bfPermisos.id-permiso = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfPermisos THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
        CREATE Permisos.
        ASSIGN 
            Permisos.id-permiso = i
            Permisos.Escritura = ttPermisos.Escritura
            Permisos.Lectura = ttPermisos.Lectura
            Permisos.Id-User = ttPermisos.IdUser
            Permisos.Id-Funcionalidad = ttPermisos.IdFuncionalidad.                
           
    END.

    RELEASE Permisos.


END PROCEDURE.

PROCEDURE PutPermisos:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/


END PROCEDURE.

