@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : almacen.p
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


/* ***************************  Main Block  *************************** */
DEFINE TEMP-TABLE ttAlmacen NO-UNDO
    FIELD IdAlmacen    AS CHARACTER         
    FIELD Descr AS CHARACTER 
    FIELD Resp AS CHARACTER
    FIELD CalleNo AS CHARACTER
    FIELD Colonia AS CHARACTER
    FIELD IdCiudad AS INTEGER
    FIELD IdEstado AS CHARACTER
    FIELD IdPais AS CHARACTER 
    FIELD CP AS CHARACTER
    FIELD Tel1 AS CHARACTER 
    FIELD Tel2 AS CHARACTER
    FIELD Fax AS CHARACTER 
    FIELD Prefijo AS CHARACTER
    FIELD Tipo AS CHARACTER 
    FIELD TpoArt AS CHARACTER 
    FIELD Iniciales AS CHARACTER 
    FIELD Interno AS LOGICAL
    FIELD Clave AS INTEGER 
    FIELD TipoCedis AS LOGICAL 
    FIELD ClavePick AS INTEGER 
    FIELD ClaveRack AS INTEGER 
    FIELD IdCliente AS INTEGER 
    FIELD Consigna AS LOGICAL 
    INDEX idx-act IdAlmacen ASCENDING.

DEFINE DATASET dsAlmacen FOR ttAlmacen. 


/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE DeleteAlmacen:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER IdAlm AS CHARACTER NO-UNDO.

DO TRANSACTION:
    FIND FIRST Almacen WHERE Almacen.Id-Alm = IdAlm EXCLUSIVE-LOCK NO-ERROR.
    IF AVAILABLE Almacen THEN DO:
        DELETE Almacen.
    END.
END.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetAlmacen: 
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
    DEFINE INPUT PARAMETER IdAlm AS CHARACTER NO-UNDO.
    DEFINE OUTPUT PARAMETER TABLE FOR ttAlmacen.
        
    EMPTY TEMP-TABLE ttAlmacen.  
    FOR EACH Almacen WHERE (IF IdAlm <> "" AND IdAlm <> ? THEN Almacen.Id-Alm = IdAlm ELSE TRUE) NO-LOCK :
        CREATE ttAlmacen.
        BUFFER-COPY Almacen TO ttAlmacen.    
        ASSIGN 
            ttAlmacen.IdAlmacen    = Almacen.Id-Alm
            ttAlmacen.Descr = Almacen.Refer
            ttAlmacen.IdCiudad = Almacen.Id-Ciudad
            ttAlmacen.IdEstado = Almacen.Id-Estado
            ttAlmacen.IdPais = Almacen.Id-Pais
            ttAlmacen.IdCliente = Almacen.Id-Cliente.  
        RELEASE ttAlmacen. 
    END.
END PROCEDURE. 

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PostAlmacen:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttAlmacen.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

    
    FIND FIRST ttAlmacen NO-LOCK NO-ERROR.
    
    DO TRANSACTION:
            
                CREATE Almacen.
                BUFFER-COPY ttAlmacen TO Almacen.
                ASSIGN 
                    Almacen.Id-Alm = ttAlmacen.IdAlmacen
                    Almacen.Refer = ttAlmacen.Descr
                    Almacen.Id-Ciudad = ttAlmacen.IdCiudad
                    Almacen.Id-Estado = ttAlmacen.IdEstado
                    Almacen.Id-Pais = ttAlmacen.IdPais
                    Almacen.Id-Cliente = ttAlmacen.IdCliente.
                
           
    END.

    RELEASE Almacen.

END PROCEDURE.

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE PutAlmacen:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
DEFINE INPUT PARAMETER TABLE FOR ttAlmacen.
DEFINE OUTPUT PARAMETER Mensaje AS CHARACTER NO-UNDO.

FIND FIRST ttAlmacen NO-LOCK NO-ERROR.

IF AVAILABLE ttAlmacen THEN DO:
        FIND Almacen WHERE Almacen.Id-Alm = ttAlmacen.IdAlmacen EXCLUSIVE-LOCK NO-ERROR.
        BUFFER-COPY ttAlmacen TO Almacen.
        ASSIGN 
            Almacen.Id-Alm = ttAlmacen.IdAlmacen
            Almacen.Refer = ttAlmacen.Descr
            Almacen.Id-Ciudad = ttAlmacen.IdCiudad
            Almacen.Id-Estado = ttAlmacen.IdEstado
            Almacen.Id-Pais = ttAlmacen.IdPais
            Almacen.Id-Cliente = ttAlmacen.IdCliente.
            
    END.
    
    RELEASE Almacen. 


END PROCEDURE.

