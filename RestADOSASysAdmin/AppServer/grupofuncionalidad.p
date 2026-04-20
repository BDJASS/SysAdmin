@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : grupofuncionalidad.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Sat Nov 09 12:52:33 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttGrupoFunc BEFORE-TABLE bttGrupoFunc
FIELD IdGrupoFunc AS INTEGER
FIELD Descr AS CHARACTER
FIELD IdModulo AS INTEGER
FIELD ModuloDescr AS CHARACTER. 


/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteGrupoFunc:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdGrupoFunc AS INTEGER NO-UNDO.

DO TRANSACTION:
    FIND FIRST GrupoFunc WHERE GrupoFunc.Id-GrupoFunc = IdGrupoFunc EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE GrupoFunc THEN DO:
        DELETE GrupoFunc.
    END.
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetGrupoFunc:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdModulo AS INTEGER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttGrupoFunc.

EMPTY TEMP-TABLE ttGrupoFunc.
  FOR EACH GrupoFunc WHERE (IF IdModulo <> ? AND IdModulo <> 0 THEN GrupoFunc.Id-Modulo = IdModulo ELSE TRUE) NO-LOCK:
    CREATE ttGrupoFunc.    
 
    ASSIGN ttGrupoFunc.IdGrupoFunc = GrupoFunc.Id-GrupoFunc
           ttGrupoFunc.Descr = GrupoFunc.Descr
           ttGrupoFunc.IdModulo = GrupoFunc.Id-Modulo.
           
    FIND FIRST adosa.Modulo WHERE adosa.Modulo.Id-Modulo = GrupoFunc.Id-Modulo NO-LOCK NO-ERROR.       
           
    IF AVAILABLE adosa.Modulo THEN DO: 
            ASSIGN ttGrupoFunc.ModuloDescr = adosa.Modulo.Descr.
    END.
      
    RELEASE ttGrupoFunc.
  END.
  

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostGrupoFunc:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttGrupoFunc.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfGrupoFunc FOR GrupoFunc.
    FIND FIRST ttGrupoFunc EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttGrupoFunc THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfGrupoFunc WHERE bfGrupoFunc.Id-GrupoFunc = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfGrupoFunc THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
        CREATE GrupoFunc.
        ASSIGN 
            GrupoFunc.Id-GrupoFunc = i
            GrupoFunc.Descr = ttGrupoFunc.Descr
            GrupoFunc.Id-Modulo = ttGrupoFunc.IdModulo.                
           
    END.

    RELEASE GrupoFunc.


END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutGrupoFunc:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttGrupoFunc.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttGrupoFunc NO-LOCK NO-ERROR.

IF AVAILABLE ttGrupoFunc THEN DO:
        FIND GrupoFunc WHERE GrupoFunc.Id-GrupoFunc = ttGrupoFunc.IdGrupoFunc EXCLUSIVE-LOCK NO-ERROR.
        
        ASSIGN 
            GrupoFunc.Descr = ttGrupoFunc.Descr
            GrupoFunc.Id-Modulo = ttGrupoFunc.IdModulo.
            
    END.
    
    RELEASE GrupoFunc. 

END PROCEDURE.

