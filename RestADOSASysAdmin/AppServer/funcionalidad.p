@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : funcionalidad.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Mon Nov 04 08:38:55 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */


/* ***************************  Main Block  *************************** */

DEFINE TEMP-TABLE ttFuncionalidad BEFORE-TABLE bttFuncionalida
FIELD IdFuncionalidad AS INTEGER
FIELD Descr AS CHARACTER
FIELD IdGrupoFunc AS INTEGER
FIELD DescrGrupoFunc AS CHARACTER
FIELD Icono AS CHARACTER 
FIELD Ruta AS CHARACTER. 


/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteFuncionalidad:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdFunc AS INTEGER NO-UNDO.

DO TRANSACTION:
    FIND FIRST Funcionalidad WHERE Funcionalidad.Id-Funcionalidad = IdFunc EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE Funcionalidad THEN DO:
        DELETE Funcionalidad.
    END.
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetFuncionalidad:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdFunc AS INTEGER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttFuncionalidad.

  EMPTY TEMP-TABLE ttFuncionalidad.
  FOR EACH Funcionalidad WHERE (IF IdFunc <> 0 AND IdFunc <> ? THEN Funcionalidad.Id-Funcionalidad = IdFunc ELSE TRUE) NO-LOCK:
    CREATE ttFuncionalidad.    
    //BUFFER-COPY adosa.Roles TO ttFuncionalidad.
    ASSIGN  ttFuncionalidad.IdFuncionalidad = Funcionalidad.Id-Funcionalidad
            ttFuncionalidad.Descr = Funcionalidad.Descr
            ttFuncionalidad.IdGrupoFunc = Funcionalidad.Id-GrupoFunc
            ttFuncionalidad.Icono = Funcionalidad.Icono
            ttFuncionalidad.Ruta = Funcionalidad.URL.
    FIND GrupoFunc WHERE GrupoFunc.Id-GrupoFunc = Funcionalidad.Id-GrupoFunc NO-LOCK NO-ERROR.
    IF AVAILABLE GrupoFunc THEN ttFuncionalidad.DescrGrupoFunc = GrupoFunc.Descr.        
            
    RELEASE ttFuncionalidad.
  END.


END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostFuncionalidad:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttFuncionalidad.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfFuncionalidad FOR Funcionalidad.
    FIND FIRST ttFuncionalidad EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttFuncionalidad THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfFuncionalidad WHERE bfFuncionalidad.Id-Funcionalidad = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfFuncionalidad THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
        CREATE Funcionalidad.
        ASSIGN 
            Funcionalidad.Id-Funcionalidad = i
            Funcionalidad.Descr = ttFuncionalidad.Descr
            Funcionalidad.Id-GrupoFunc = ttFuncionalidad.IdGrupoFunc
            Funcionalidad.Icono = ttFuncionalidad.Icono
            Funcionalidad.URL = ttFuncionalidad.Ruta.                
           
    END.

    RELEASE Funcionalidad.


END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutFuncionalidad:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttFuncionalidad.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttFuncionalidad NO-LOCK NO-ERROR.

IF AVAILABLE ttFuncionalidad THEN DO:
        FIND Funcionalidad WHERE Funcionalidad.Id-Funcionalidad = ttFuncionalidad.IdFuncionalidad EXCLUSIVE-LOCK NO-ERROR.
        
        ASSIGN 
            Funcionalidad.Descr = ttFuncionalidad.Descr
            Funcionalidad.Id-GrupoFunc = ttfuncionalidad.IdGrupoFunc
            Funcionalidad.Icono = ttFuncionalidad.Icono
            Funcionalidad.URL = ttFuncionalidad.Ruta.
            
    END.
    
    RELEASE Funcionalidad. 

END PROCEDURE.

