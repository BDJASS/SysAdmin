@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : sucursales.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Mon Apr 28 11:22:39 CST 2025
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

DEFINE TEMP-TABLE ttSucursales
    FIELD IdSucursal AS CHARACTER
    FIELD Descr      AS CHARACTER.

/* ********************  Preprocessor Definitions  ******************** */


/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetSucursales:
    /*------------------------------------------------------------------------------
     Purpose:
     Notes:
    ------------------------------------------------------------------------------*/
    DEFINE OUTPUT PARAMETER TABLE FOR ttSucursales.
    
    FOR EACH Depto NO-LOCK
    WHERE CAN-FIND(FIRST Caja
                   WHERE Caja.Id-Depto = Depto.Id-Depto):
    CREATE ttSucursales.
        ASSIGN 
            ttSucursales.IdSucursal = Depto.Id-Depto
            ttsucursales.Descr      = Depto.Nombre.               
    
        RELEASE ttSucursales.
END.

/*    FOR EACH Almacen WHERE Almacen.Tipo = "S"       */
/*        OR Almacen.Tipo = "T" NO-LOCK:              */
/*        CREATE ttSucursales.                        */
/*        ASSIGN                                      */
/*            ttSucursales.IdSucursal = Almacen.Id-Alm*/
/*            ttsucursales.Descr      = Almacen.Refer.*/
/*    //display Almacen.Id-Alm                        */
/*            //Refer                                 */
/*            //Tipo.                                 */
/*        RELEASE ttSucursales.                       */
/*    END.                                            */

END PROCEDURE.

