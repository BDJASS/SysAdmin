@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : clitotsaldo.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Wed Feb 26 17:28:35 CST 2025
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* ********************  Preprocessor Definitions  ******************** */


/* ***************************  Main Block  *************************** */

DEFINE BUFFER bfMovCliente FOR MovCliente.

/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetTotalSaldo:
    /*------------------------------------------------------------------------------
     Purpose:
     Notes:
    ------------------------------------------------------------------------------*/
    DEFINE INPUT PARAMETER IdCliente LIKE Cliente.Id-Cliente NO-UNDO.
    DEFINE OUTPUT PARAMETER opMensaje AS CHARACTER NO-UNDO.
    DEFINE VARIABLE vSaldo AS DECIMAL NO-UNDO.
    
    ASSIGN opMensaje = "".
    
    FOR EACH MovCliente WHERE MovCliente.Id-Cliente = IdCliente
        AND MovCliente.Id-MC <= 3
        AND MovCliente.Saldo > 0 NO-LOCK BY MovCliente.RefSaldo:
        ASSIGN 
            vSaldo = 0.
        FOR EACH bfMovCliente WHERE bfMovCliente.Refsaldo = MovCliente.Refsaldo
            AND bfMovCliente.Afectado = FALSE NO-LOCK:
            ASSIGN 
                vSaldo = vSaldo + bfMovCliente.Importe.
        END.
        IF vSaldo <= 0 THEN 
        DO:                  
            ASSIGN opMensaje = "El cliente [" + STRING(IdCliente) + "] no tiene saldo pendiente por cobrar.".
        END.
    END.
            
END PROCEDURE.

