@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : indicacioncob.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis7
    Created     : Wed Dec 04 09:21:43 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */


/* ***************************  Main Block  *************************** */
DEFINE TEMP-TABLE ttIndCob
    FIELD IdIndCob LIKE IndCob.Id-IndCob
    FIELD Descr LIKE IndCob.Descr.


/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteIndicacion:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdIndCob AS INTEGER NO-UNDO.

DO TRANSACTION:
    FIND FIRST IndCob WHERE IndCob.Id-IndCob = IdIndCob EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE IndCob THEN DO:
        DELETE IndCob.
    END.
END.


END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE Getindicacion:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
    DEFINE INPUT PARAMETER ipIndCob LIKE IndCob.Id-IndCob NO-UNDO.
    DEFINE OUTPUT PARAMETER TABLE FOR ttIndCob.

    EMPTY TEMP-TABLE ttIndCob.
    FOR EACH adosa.IndCob WHERE (IF ipIndCob <> 0 AND ipIndCob <> ? THEN IndCob.Id-IndCob = ipIndCob ELSE TRUE) NO-LOCK BY IndCob.Descr:
        CREATE ttIndCob.    
        ASSIGN ttIndCob.IdIndCob = IndCob.Id-IndCob
               ttIndCob.Descr = IndCob.Descr.
        RELEASE ttIndCob.
    END.
 
END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostIndicacion:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttIndCob.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfIndCob FOR IndCob.
    FIND FIRST ttIndCob EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttIndCob THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfIndCob WHERE bfIndCob.Id-IndCob = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfIndCob THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
                CREATE IndCob.
                //BUFFER-COPY ttModulo TO adosa.Modulo.
                ASSIGN 
                    IndCob.Id-IndCob = i
                    IndCob.Descr = ttIndCob.Descr.
                           
    END.

    RELEASE IndCob.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutIndicacion:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttIndCob.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttIndCob NO-LOCK NO-ERROR.

IF AVAILABLE ttIndCob THEN DO:
        FIND IndCob WHERE IndCob.Id-IndCob = ttIndCob.IdIndCob EXCLUSIVE-LOCK NO-ERROR.
        
        ASSIGN 
            IndCob.Descr = ttIndCob.Descr.
            
    END.
    
    RELEASE IndCob. 

END PROCEDURE.

