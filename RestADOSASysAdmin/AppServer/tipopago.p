@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : tipopago.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Mon Nov 04 09:43:10 CST 2024
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */
DEFINE TEMP-TABLE ttTipoPago BEFORE-TABLE bttTipoPago
FIELD IdTP AS INTEGER
FIELD Descr AS CHARACTER
FIELD Depositar AS LOGICAL
FIELD MN AS LOGICAL
FIELD Solbanc AS LOGICAL
INDEX idx-tp IS  PRIMARY  UNIQUE  IdTP  ASCENDING. 

DEFINE DATASET dsTipoPago FOR ttTipoPago.

/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetTipoPago:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdTP AS INTEGER NO-UNDO.
DEFINE OUTPUT PARAMETER TABLE FOR ttTipoPago.

  EMPTY TEMP-TABLE ttTipoPago.
  FOR EACH TipoPago WHERE (IF IdTP <> 0 AND IdTP <> ? THEN TipoPago.Id-Tp = IdTP ELSE TRUE) NO-LOCK BY TipoPago.Descr:
    CREATE ttTipoPago.    
    BUFFER-COPY TipoPago TO ttTipoPago.
    ASSIGN ttTipoPago.IdTP = TipoPago.Id-Tp.
    RELEASE ttTipoPago.
  END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostTipoPago:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttTipoPago.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    DEF VAR i AS INTEGER NO-UNDO INITIAL 0.    
    
    DEFINE BUFFER bfTipoPago FOR TipoPago.
    FIND FIRST ttTipoPago EXCLUSIVE-LOCK NO-ERROR.
    IF NOT AVAILABLE ttTipoPago THEN RETURN.
    blk1:
    DO WHILE TRUE:
        i = i + 1.
        FIND FIRST bfTipoPago WHERE bfTipoPago.Id-Tp = i NO-LOCK NO-ERROR.
        IF AVAILABLE bfTipoPago THEN NEXT.
        ELSE LEAVE blk1.
    END.
        
    DO TRANSACTION:
            
                CREATE TipoPago.
                BUFFER-COPY ttTipoPago TO TipoPago.
                ASSIGN 
                    TipoPago.Id-Tp = i.
                
           
    END.

    RELEASE TipoPago.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutTipoPago:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttTipoPago.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttTipoPago NO-LOCK NO-ERROR.

IF AVAILABLE ttTipoPago THEN DO:
        FIND TipoPago WHERE TipoPago.Id-Tp = ttTipoPago.IdTP EXCLUSIVE-LOCK NO-ERROR.
        BUFFER-COPY ttTipoPago TO TipoPago.
        ASSIGN 
            TipoPago.Id-Tp = ttTipoPago.IdTP.
            
    END.
    
    RELEASE TipoPago. 

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteTipoPago:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdTP AS INTEGER NO-UNDO.

DO TRANSACTION:
    FIND FIRST TipoPago WHERE TipoPago.Id-Tp = IdTP EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE TipoPago THEN DO:
        DELETE TipoPago.
    END.
END.

END PROCEDURE.
