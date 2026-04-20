@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").

/*------------------------------------------------------------------------
    File        : detdevolucion.p
    Purpose     : 

    Syntax      :

    Description : 

    Author(s)   : sis6
    Created     : Thu Feb 27 17:28:34 CST 2025
    Notes       :
  ----------------------------------------------------------------------*/

/* ***************************  Definitions  ************************** */

BLOCK-LEVEL ON ERROR UNDO, THROW.

DEFINE TEMP-TABLE ttDev
    FIELD IdDev AS INTEGER  
    FIELD FecReg AS DATE
    FIELD IdTipoVenta AS INTEGER
    FIELD TipoVentaDescr AS CHARACTER
    FIELD IdCliente AS INTEGER
    FIELD IdFactura AS CHARACTER
    FIELD RazonSocial AS CHARACTER
    FIELD TipoPrecio AS CHARACTER
    FIELD TipoPrecioDescr AS CHARACTER
    FIELD CalleNo AS CHARACTER 
    FIELD IdMotivo AS INTEGER
    FIELD MotivoDescr AS CHARACTER
    FIELD Colonia AS CHARACTER
    FIELD CP AS CHARACTER
    FIELD Bultos AS INTEGER
    FIELD IdPer AS CHARACTER
    FIELD Ciudad AS CHARACTER
    FIELD Coment1 AS CHARACTER
    FIELD Coment2 AS CHARACTER
    FIELD Coment3 AS CHARACTER
    FIELD Subtotal AS DECIMAL
    FIELD IVA AS DECIMAL
    FIELD Tot AS DECIMAL.
    
DEFINE TEMP-TABLE ttDetDev
    FIELD IdDev AS INTEGER 
    FIELD IdArticulo AS CHARACTER
    FIELD Descr AS CHARACTER
    FIELD IdPres AS INTEGER
    FIELD PresDescr AS CHARACTER 
    FIELD Cant AS DECIMAL 
    FIELD PrecUnit AS DECIMAL 
    FIELD PorcDesc AS DECIMAL 
    FIELD Importe AS DECIMAL.

DEFINE DATASET dsDevolucion FOR ttDev, ttDetDev DATA-RELATION Devoluciones FOR ttDev, ttDetDev RELATION-FIELDS (IdDev, IdDev) NESTED.

/* ********************  Preprocessor Definitions  ******************** */


/* ***************************  Main Block  *************************** */



/* **********************  Internal Procedures  *********************** */

@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE GetDetDevolucion:
/*------------------------------------------------------------------------------
 Purpose:
 Notes:
------------------------------------------------------------------------------*/
    DEFINE INPUT PARAMETER ipDev LIKE Prov.Id-Prov NO-UNDO.    
    DEFINE OUTPUT PARAMETER opcJson AS LONGCHAR NO-UNDO.
    
    FIND Devolucion WHERE Devolucion.Id-Dev = ipDev NO-LOCK NO-ERROR.
    
    IF AVAILABLE Devolucion THEN DO:
        FIND Cliente WHERE Cliente.Id-Cliente = Devolucion.Id-Cliente NO-LOCK NO-ERROR.
        FIND MotivoDev WHERE MotivoDev.Id-Motivo = Devolucion.Id-Motivo NO-LOCK NO-ERROR.
        FIND ciudad OF cliente NO-LOCK NO-ERROR.
        FIND estado OF ciudad NO-LOCK NO-ERROR.
        
        CREATE ttDev.
        ASSIGN ttDev.IdDev = Devolucion.Id-Dev
               ttDev.FecReg = Devolucion.FecReg
               ttDev.IdTipoVenta = Devolucion.TipoVenta
               ttDev.IdCliente = Devolucion.Id-Cliente
               ttDev.IdFactura = Devolucion.Id-Factura
               ttDev.RazonSocial = Devolucion.RazonSocial
               ttDev.TipoPrecio = Devolucion.TipoPrecio
               ttDev.CalleNo = Cliente.CalleNo
               ttDev.IdMotivo = Devolucion.Id-Motivo
               ttDev.MotivoDescr = MotivoDev.Descr
               ttDev.Colonia = Cliente.Colonia
               ttDev.CP = Cliente.CP
               ttDev.Bultos = Devolucion.Bultos
               ttDev.IdPer = Devolucion.Id-Per
               ttDev.Ciudad = (ciudad.nombre + "," + Estado.NomCto)
               ttDev.Coment1 = Devolucion.Coment[1]
               ttDev.Coment2 = Devolucion.Coment[2]
               ttDev.Coment3 = Devolucion.Coment[3]
               ttDev.Subtotal = Devolucion.Subtotal
               ttDev.IVA = Devolucion.IVA
               ttDev.Tot = Devolucion.Tot.
        
        
        IF devolucion.tipoventa = 3 THEN
            ASSIGN ttDev.TipoVentaDescr = "CREDITO".
        ELSE IF devolucion.Tipoventa = 2 THEN
            ASSIGN ttDev.TipoVentaDescr = "CONTADO".
        ELSE ASSIGN ttDev.TipoVentaDescr = "TICKET".
        
        IF CAN-DO("I,i,1",Devolucion.TipoPrecio) THEN
            ASSIGN ttDev.TipoPrecioDescr = "PUBLICO".
        ELSE ASSIGN ttDev.TipoPrecioDescr = "MAYOREO".
        
        
        FOR EACH DetDev WHERE DetDev.Id-Dev = Devolucion.Id-Dev NO-LOCK:
            CREATE ttDetDev.
            ASSIGN
                ttDetDev.IdDev = DetDev.Id-Dev
                ttDetDev.IdArticulo = DetDev.Id-Articulo
                ttDetDev.Descr = DetDev.Descr
                ttDetDev.IdPres = DetDev.Id-Pres
                ttDetDev.Cant = DetDev.Cant
                ttDetDev.PrecUnit = DetDev.PrecUnit
                ttDetDev.PorcDesc = DetDev.PorcDesc
                ttDetDev.Importe = DetDev.Importe.
                
            FIND ArtPres WHERE ArtPres.Id-Articulo = DetDev.Id-Articulo 
                           AND ArtPres.Id-Pres     = DetDev.Id-Pres NO-LOCK NO-ERROR.
           ASSIGN ttDetDev.PresDescr = IF AVAILABLE ArtPres THEN ArtPres.Descr ELSE ''.
            
        END.
    END.
    DATASET dsDevolucion:WRITE-JSON("LONGCHAR", opcJson, TRUE).
END PROCEDURE.

