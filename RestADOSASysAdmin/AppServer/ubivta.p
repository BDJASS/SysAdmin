@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : Ubivta.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis10
    Created     : Thu Oct 24 11:18:06 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttUbiVta BEFORE-TABLE bttUbiVta
FIELD IdUbiVta AS CHARACTER
FIELD Descr AS CHARACTER
FIELD Activo AS LOGICAL
FIELD IdUbiBod AS CHARACTER
FIELD PregImPeCo AS LOGICAL
INDEX idx-ubi IS  PRIMARY  UNIQUE  IdUbiVta  ASCENDING. 

DEFINE DATASET dsUbiVta FOR ttUbiVta.

/* ***************************  Main Block  *************************** */


/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteUbiVta:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdUbiVta AS CHARACTER NO-UNDO.

DO TRANSACTION:
    FIND FIRST UbiVta WHERE UbiVta.id-ubivt = IdUbiVta EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE UbiVta THEN DO:
        DELETE UbiVta.
    END.
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetUbivta: 
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
    DEFINE INPUT PARAMETER IdUbiVta AS CHARACTER NO-UNDO.
    DEFINE OUTPUT PARAMETER TABLE FOR ttUbiVta.

    EMPTY TEMP-TABLE ttUbiVta.  
    FOR EACH UbiVta  WHERE UbiVta.Activo = YES AND (IF IdUbiVta <> ? AND IdUbiVta <> "" THEN UbiVta.id-ubivta = IdUbiVta ELSE TRUE) NO-LOCK:  
        CREATE ttUbiVta.   
        BUFFER-COPY UbiVta TO ttUbiVta. 
        ASSIGN  
            ttUbiVta.IdUbiVta    = UbiVta.Id-Ubivta
            ttUbiVta.IdUbiBod = UbiVta.Id-UbiBod.  
        RELEASE ttUbiVta. 
    END.    
END PROCEDURE.  

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostUbiVta:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttUbiVta.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.
        
    DO TRANSACTION:
            
                CREATE UbiVta.
                BUFFER-COPY ttUbiVta TO UbiVta.
                ASSIGN 
                    UbiVta.id-ubivta = ttUbiVta.IdUbiVta
                    UbiVta.Id-UbiBod = ttUbiVta.IdUbiBod.                
           
    END.

    RELEASE TabMC.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutUbiVta:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttUbiVta.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttUbiVta NO-LOCK NO-ERROR.

IF AVAILABLE ttUbiVta THEN DO:
        FIND UbiVta WHERE UbiVta.id-ubivta = ttUbiVta.IdUbiVta EXCLUSIVE-LOCK NO-ERROR.
        BUFFER-COPY ttUbiVta TO UbiVta.
        ASSIGN 
            UbiVta.id-ubivta = ttUbiVta.IdUbiVta.
            
    END.
    
    RELEASE UbiVta. 

END PROCEDURE.

