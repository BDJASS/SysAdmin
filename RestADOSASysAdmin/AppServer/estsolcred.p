@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : estsolcred.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Tue Jan 07 10:36:09 CST 2025
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttEstatus BEFORE-TABLE bttEstatus
FIELD IdEstatus AS INTEGER
FIELD Descr AS CHARACTER
INDEX IdxEstatus IS  PRIMARY  UNIQUE  IdEstatus  ASCENDING. 

DEFINE DATASET dsEstatus FOR ttEstatus.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteEstatus:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdEstatus AS INTEGER NO-UNDO.

DO TRANSACTION:
    FIND FIRST EstSolCred WHERE EstSolCred.Id-EstSolCred = IdEstatus EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE EstSolCred THEN DO:
        DELETE EstSolCred.
    END.
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetEstatus:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdEstatus AS INTEGER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttEstatus.

  EMPTY TEMP-TABLE ttEstatus.
  FOR EACH EstSolCred WHERE (IF IdEstatus <> 0 AND IdEstatus <> ? THEN EstSolCred.Id-EstSolCred = IdEstatus ELSE TRUE) NO-LOCK BY EstSolCred.Id-EstSolCred:
    CREATE ttEstatus.    
    BUFFER-COPY EstSolCred TO ttEstatus.
    ASSIGN ttEstatus.IdEstatus = EstSolCred.Id-EstSolCred.
    RELEASE ttEstatus.
  END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostEstatus:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttEstatus.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfEstatus FOR EstSolCred.
    FIND FIRST ttEstatus EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttEstatus THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfEstatus WHERE bfEstatus.Id-EstSolCred = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfEstatus THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
                CREATE EstSolCred.
                BUFFER-COPY ttEstatus TO EstSolCred.
                ASSIGN 
                    EstSolCred.Id-EstSolCred = i.
                
           
    END.

    RELEASE EstSolCred.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutEstatus:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttEstatus.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttEstatus NO-LOCK NO-ERROR.

IF AVAILABLE ttEstatus THEN DO:
        FIND EstSolCred WHERE EstSolCred.Id-EstSolCred = ttEstatus.IdEstatus EXCLUSIVE-LOCK NO-ERROR.
        BUFFER-COPY ttEstatus TO EstSolCred.
        ASSIGN 
            EstSolCred.Id-EstSolCred = ttEstatus.IdEstatus.
            
    END.
    
    RELEASE EstSolCred. 

END PROCEDURE.

