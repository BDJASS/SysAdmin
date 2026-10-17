@openapi.openedge.export FILE(type="REST", executionMode="single-run", useReturnValue="false", writeDataSetBeforeImage="false").
/*------------------------------------------------------------------------
    File        : metagrupo-real.p
    Purpose     : LLENADO de la venta REAL de las metas por grupo.
                  Recalcula MetaGrupo.Real[1..12] (venta real neta por mes,
                  por grupo) y el detalle por vendedor en VtaRealVend,
                  replicando la columna TOTAL NETO del reporte vtac2020.p
                  ("Ventas por Vendedor por Departamento (Sin/IVA)").

    Description : Proceso de fondo, para corrida nocturna programada.

                  REEJECUTABLE N VECES ("plancha"): cada corrida vuelve a
                  calcular los periodos en rango y SOBREESCRIBE lo que
                  hubiera. No acumula, no duplica y no deja renglones
                  viejos. Que el mismo mes de hoy 90 y manana 100 es el
                  comportamiento correcto: las cancelaciones y ajustes son
                  retroactivos y el numero debe moverse.

                  Por cada mes con fecha ya iniciada del anio en curso y
                  del anterior:
                    1) arma el rango del mes (dia 1 al ultimo dia, o al
                       dia de corte si el mes va en curso);
                    2) acumula por vendedor contado, credito, devoluciones
                       y cancelaciones retroactivas;
                    3) TNeto = (TContado + TCredito) - TDev - TCanc;
                    4) plancha VtaRealVend del periodo y deja en
                       MetaGrupo.Real[mes] la SUMA del TNeto de los
                       vendedores del grupo, con FecReal[mes] = dia hasta
                       el que quedo calculado.    

    Author      : SIS10 - JASS
    Created     : 2026-08-03      

    USO
    ---
    Corrida normal (anio actual + anterior, corte hoy):
        _progres -b -p metagrupo-real.p ...

    Con parametro de sesion  -param "<anio>,<fecha corte>":
        -param "2026,31/07/2026"    recalcula 2026 y 2025 con corte 31/Jul
        -param "2026"               recalcula 2026 y 2025 con corte hoy
    La fecha de corte va en formato dd/mm/aaaa.

    NOTAS DE FIDELIDAD CON vtac2020.p
    ---------------------------------
    Se replica la logica del reporte al pie de la letra para que los
    numeros cuadren, incluidas tres cosas que conviene tener presentes:

    a) El grupo es el del VENDEDOR (Vendedor.Id-UbiVta), no el del
       documento (Remision.Id-Ubic). Un documento cuyo vendedor no exista
       en el catalogo Vendedor, o cuyo grupo no exista en UbiVta, NO se
       cuenta -- igual que el reporte, que recorre UbiVta -> Vendedor.

    b) El reporte solo lista (y por lo tanto solo suma al total del grupo)
       los vendedores con NRemision <> 0 OR NFactura <> 0 OR NDev <> 0.
       Un vendedor que en el mes SOLO tuvo cancelaciones retroactivas
       queda fuera del renglon y fuera del total. Se conserva ese criterio;
       si el area quiere que esas cancelaciones si resten, hay que cambiarlo
       en los dos lados (aqui y en el reporte) para que sigan cuadrando.

    c) Las ventas en moneda extranjera se convierten con Factura.TipoCambio,
       pero las CANCELACIONES no (el reporte no aplica el tipo de cambio en
       ese bloque). Se replica igual.

    Ademas, el reporte declara TFacCanc como INTEGER y le acumula importes
    decimales, o sea trunca centavos de las cancelaciones. Aqui TCanc es
    DECIMAL, asi que contra el reporte carácter puede haber diferencia de
    centavos hasta que se corrija alla.

    POR QUE NO SE COPIO EL RECORRIDO DEL REPORTE
    --------------------------------------------
    vtac2020.p recorre vendedor por vendedor y por cada uno barre Remision,
    Factura y Devolucion filtrando por fecha. Correr eso 24 veces (12 meses
    x 2 anios) es justamente lo que hace inviable la consulta en linea.
    Aqui se invierte: UN barrido por tabla sobre la ventana completa de los
    dos anios, bracketeado por fecha, repartiendo cada documento al mes que
    le toca. Los filtros por documento son identicos, de modo que el
    resultado es el mismo con una fraccion de las lecturas.

    INDICES QUE CONVIENE VERIFICAR
    ------------------------------
    Los cuatro barridos bracketean por fecha: Remision.FecReg,
    Factura.FecReg, Devolucion.FecReg y -- para las cancelaciones --
    Remision.FecCanc y Factura.FecCanc. No se fuerza USE-INDEX a proposito:
    forzar un indice cuya composicion no se conoce puede volver el barrido
    mas lento, no mas rapido. Antes de dejarlo en produccion vale correr un
    XREF/analisis de indices sobre este .p: si FecCanc no esta indexado, el
    bloque de cancelaciones hace barrido de tabla y ahi conviene agregar el
    indice.

    TABLAS QUE ESCRIBE (dar de alta antes de correr; ver
    Docs/metagrupo-DisenoTablas.md)
      MetaGrupo    Id-UbiVta, Anio, Presup[12], Real[12], FecReal[12], ...
      VtaRealVend  Id-UbiVta, Anio, Mes, Id-Vendedor, FecIni, FecFin,
                   NContado, TContado, NCredito, TCredito, NDev, TDev,
                   NCanc, TCanc, TNeto, FecAct, HorAct
  ----------------------------------------------------------------------*/

BLOCK-LEVEL ON ERROR UNDO, THROW.

/* =====================  CONFIGURACION  ============================== */
/* Anios a calcular hacia atras contando el base: 2 = base y el anterior */
DEFINE VARIABLE iAnios AS INTEGER NO-UNDO INITIAL 2.

/* =====================  TRABAJO  ==================================== */
DEFINE VARIABLE iAnioBase AS INTEGER NO-UNDO.
DEFINE VARIABLE dtCorte   AS DATE    NO-UNDO.
DEFINE VARIABLE dtIni     AS DATE    NO-UNDO.   /* inicio ventana global */
DEFINE VARIABLE iPeriodos AS INTEGER NO-UNDO.
DEFINE VARIABLE iRenglon  AS INTEGER NO-UNDO.
DEFINE VARIABLE iBorrados AS INTEGER NO-UNDO.
DEFINE VARIABLE cMsg      AS CHARACTER NO-UNDO.
DEFINE VARIABLE dTotReal  AS DECIMAL   NO-UNDO.   /* suma de todo lo grabado */
DEFINE VARIABLE cFecIni   AS CHARACTER NO-UNDO.   /* inicio de la corrida    */

/* Buzon de aviso de la corrida (correo de control del batch). Al ser proceso
   de fondo no hay usuario/front: se avisa a los buzones de desarrollo. */
DEFINE VARIABLE cCorreoAviso AS CHARACTER NO-UNDO
    INITIAL "desarrollo10@adosa.com.mx".

/* Candado de corrida unica: el endpoint es un GET sincrono que tarda ~1 hora;
   si el cliente/cron/proxy hace timeout puede RELANZAR la peticion y arrancar
   corridas en paralelo (que se pisan en grabaResultado y mandan varios correos).
   Mientras exista este archivo con menos de 3 horas, otra invocacion no corre. */
DEFINE VARIABLE cLockFile AS CHARACTER NO-UNDO
    INITIAL "/usr3/tmp/metagrupo-real.lock".

/* Mapa vendedor -> grupo (replica el recorrido UbiVta -> Vendedor) */
DEFINE TEMP-TABLE ttVend NO-UNDO
    FIELD IdVendedor AS CHARACTER
    FIELD IdUbiVta   AS CHARACTER
    INDEX Idx-Vend IS UNIQUE PRIMARY IdVendedor.

/* Periodos (mes) a recalcular, con su rango de fechas */
DEFINE TEMP-TABLE ttPeriodo NO-UNDO
    FIELD Anio   AS INTEGER
    FIELD Mes    AS INTEGER
    FIELD FecIni AS DATE
    FIELD FecFin AS DATE
    INDEX Idx-Per IS UNIQUE PRIMARY Anio Mes.

/* Acumulador vendedor x periodo */
DEFINE TEMP-TABLE ttCalc NO-UNDO
    FIELD IdUbiVta   AS CHARACTER
    FIELD Anio       AS INTEGER
    FIELD Mes        AS INTEGER
    FIELD IdVendedor AS CHARACTER
    FIELD NContado   AS INTEGER
    FIELD TContado   AS DECIMAL
    FIELD NCredito   AS INTEGER
    FIELD TCredito   AS DECIMAL
    FIELD NDev       AS INTEGER
    FIELD TDev       AS DECIMAL
    FIELD NCanc      AS INTEGER
    FIELD TCanc      AS DECIMAL
    INDEX Idx-Calc IS UNIQUE PRIMARY Anio Mes IdUbiVta IdVendedor.

DEFINE BUFFER b-Remision FOR Remision.

/* ***************************  Main Block  *************************** */


@openapi.openedge.export(type="REST", useReturnValue="false", writeDataSetBeforeImage="false").
PROCEDURE EjecucionProcedure:

DEFINE VARIABLE lCorro AS LOGICAL NO-UNDO.

/* Candado de corrida unica: si una peticion previa sigue corriendo (el proceso
   tarda ~1 hora y el cliente/cron/proxy puede reintentar el GET por timeout),
   esta invocacion se ignora sin procesar ni mandar correo. Asi solo la primera
   corrida del lote hace el trabajo y envia UN correo. */
RUN tomaLock (OUTPUT lCorro).
IF NOT lCorro THEN DO:
    RUN escribeLog (INPUT "metagrupo-real: corrida IGNORADA, ya hay una en "
                        + "proceso (candado " + cLockFile + ").").
    RETURN.
END.

/* Marca de tiempo del arranque y reset del cronometro (ETIME) para medir la
   duracion total de la corrida y reportarla en el correo de aviso. */
ASSIGN cFecIni = STRING(TODAY, "99/99/9999") + " " + STRING(TIME, "HH:MM:SS").
ETIME(YES).

RUN preparaConfig.
RUN cargaVendedores.
RUN cargaPeriodos.

RUN acumulaContado.
RUN acumulaCredito.
RUN acumulaDevoluciones.
RUN acumulaCancelaciones.

RUN grabaResultado.

ASSIGN cMsg = "metagrupo-real: " + STRING(iPeriodos) + " periodo(s) "
            + "(" + STRING(iAnioBase - iAnios + 1) + ".." + STRING(iAnioBase)
            + "), corte " + STRING(dtCorte, "99/99/9999")
            + ", " + STRING(iRenglon) + " renglon(es) de detalle, "
            + STRING(iBorrados) + " reemplazado(s).".
RUN escribeLog (INPUT cMsg).
MESSAGE cMsg.

/* Aviso de ejecucion (no critico): confirma que la corrida termino y manda
   los datos del resumen para revisar que todo quedo bien. */
RUN enviaCorreoEjecucion.

RUN liberaLock.
RETURN.

/* Ante cualquier error se libera el candado (si no, un fallo dejaria bloqueada
   la corrida del dia siguiente) y se deja el error en bitacora. */
CATCH e AS Progress.Lang.Error:
    RUN liberaLock.
    RUN escribeLog (INPUT "ERROR metagrupo-real: " + e:GetMessage(1)).
END CATCH.

END PROCEDURE.
/* **********************  Internal Procedures  *********************** */

PROCEDURE preparaConfig:
/*------------------------------------------------------------------------------
 Purpose: Resuelve anio base y fecha de corte. Sin parametro de sesion:
          anio actual y corte HOY.
 Notes:   -param "<anio>[,<dd/mm/aaaa>]"
------------------------------------------------------------------------------*/
    DEFINE VARIABLE cPar AS CHARACTER NO-UNDO.
    DEFINE VARIABLE iDia AS INTEGER   NO-UNDO.
    DEFINE VARIABLE iMes AS INTEGER   NO-UNDO.
    DEFINE VARIABLE iAno AS INTEGER   NO-UNDO.
    DEFINE VARIABLE cFec AS CHARACTER NO-UNDO.

    ASSIGN iAnioBase = YEAR(TODAY)
           dtCorte   = TODAY
           cPar      = SESSION:PARAMETER.

    IF cPar = ? OR TRIM(cPar) = "" THEN RETURN.

    /* Anio base */
    ASSIGN iAnioBase = INTEGER(TRIM(ENTRY(1, cPar))) NO-ERROR.
    IF ERROR-STATUS:ERROR OR iAnioBase = ? OR iAnioBase < 1900 THEN
        ASSIGN iAnioBase = YEAR(TODAY).

    /* Fecha de corte dd/mm/aaaa */
    IF NUM-ENTRIES(cPar) >= 2 THEN DO:
        ASSIGN cFec = TRIM(ENTRY(2, cPar)).
        IF NUM-ENTRIES(cFec, "/") = 3 THEN DO:
            ASSIGN iDia = INTEGER(ENTRY(1, cFec, "/"))
                   iMes = INTEGER(ENTRY(2, cFec, "/"))
                   iAno = INTEGER(ENTRY(3, cFec, "/")) NO-ERROR.
            IF NOT ERROR-STATUS:ERROR THEN DO:
                ASSIGN dtCorte = DATE(iMes, iDia, iAno) NO-ERROR.
                IF ERROR-STATUS:ERROR OR dtCorte = ? THEN
                    ASSIGN dtCorte = TODAY.
            END.
        END.
    END.

    /* El corte nunca puede rebasar hoy: no hay ventas del futuro */
    IF dtCorte > TODAY THEN ASSIGN dtCorte = TODAY.
END PROCEDURE.


PROCEDURE cargaVendedores:
/*------------------------------------------------------------------------------
 Purpose: Mapa vendedor -> grupo, con el MISMO criterio del reporte: solo
          vendedores que cuelgan de un UbiVta existente.
 Notes:   A diferencia del reporte, NO se aplica el recorte por
          Usuario.Id-Ubicacion ('11'/'12'): el batch calcula todos los
          grupos. Ese filtro, si se quiere, va en el GET del REST.
------------------------------------------------------------------------------*/
    FOR EACH UbiVta NO-LOCK,
        EACH Vendedor NO-LOCK WHERE Vendedor.Id-UbiVta = UbiVta.Id-UbiVta:

        IF CAN-FIND(FIRST ttVend
                    WHERE ttVend.IdVendedor = Vendedor.Id-Vendedor) THEN NEXT.

        CREATE ttVend.
        ASSIGN ttVend.IdVendedor = Vendedor.Id-Vendedor
               ttVend.IdUbiVta   = Vendedor.Id-UbiVta.
    END.
    RELEASE ttVend.
END PROCEDURE.


PROCEDURE cargaPeriodos:
/*------------------------------------------------------------------------------
 Purpose: Un periodo por cada mes ya iniciado de los anios en rango.
 Notes:   El mes en curso se corta en dtCorte; los cerrados llegan al
          ultimo dia del mes. dtIni queda como inicio de la ventana global.
------------------------------------------------------------------------------*/
    DEFINE VARIABLE iAno AS INTEGER NO-UNDO.
    DEFINE VARIABLE iMes AS INTEGER NO-UNDO.
    DEFINE VARIABLE dtI  AS DATE    NO-UNDO.
    DEFINE VARIABLE dtF  AS DATE    NO-UNDO.

    ASSIGN dtIni = DATE(1, 1, iAnioBase - iAnios + 1).

    DO iAno = iAnioBase - iAnios + 1 TO iAnioBase:
        DO iMes = 1 TO 12:
            ASSIGN dtI = DATE(iMes, 1, iAno)
                   dtF = (IF iMes = 12
                          THEN DATE(1, 1, iAno + 1) - 1
                          ELSE DATE(iMes + 1, 1, iAno) - 1).

            /* Mes que todavia no empieza: no hay nada que calcular */
            IF dtI > dtCorte THEN NEXT.
            /* Mes en curso: se corta en la fecha de corte */
            IF dtF > dtCorte THEN ASSIGN dtF = dtCorte.

            CREATE ttPeriodo.
            ASSIGN ttPeriodo.Anio   = iAno
                   ttPeriodo.Mes    = iMes
                   ttPeriodo.FecIni = dtI
                   ttPeriodo.FecFin = dtF
                   iPeriodos        = iPeriodos + 1.
        END.
    END.
    RELEASE ttPeriodo.
END PROCEDURE.


PROCEDURE ubicaCalc:
/*------------------------------------------------------------------------------
 Purpose: Deja disponible (creandolo si hace falta) el acumulador del
          vendedor en el periodo. Al regresar, ttCalc queda posicionado.
------------------------------------------------------------------------------*/
    DEFINE INPUT PARAMETER pAnio  AS INTEGER   NO-UNDO.
    DEFINE INPUT PARAMETER pMes   AS INTEGER   NO-UNDO.
    DEFINE INPUT PARAMETER pGrupo AS CHARACTER NO-UNDO.
    DEFINE INPUT PARAMETER pVend  AS CHARACTER NO-UNDO.

    FIND FIRST ttCalc
         WHERE ttCalc.Anio       = pAnio
           AND ttCalc.Mes        = pMes
           AND ttCalc.IdUbiVta   = pGrupo
           AND ttCalc.IdVendedor = pVend NO-ERROR.
    IF AVAILABLE ttCalc THEN RETURN.

    CREATE ttCalc.
    ASSIGN ttCalc.Anio       = pAnio
           ttCalc.Mes        = pMes
           ttCalc.IdUbiVta   = pGrupo
           ttCalc.IdVendedor = pVend.
END PROCEDURE.


PROCEDURE acumulaContado:
/*------------------------------------------------------------------------------
 Purpose: Contado (Remision) por vendedor y mes de FecReg.
 Notes:   Mismos filtros de vtac2020.p: TipoVenta <> 0, no canceladas, y
          descarte de la remision que ya viene de ticket o de folio fiscal
          anterior (para no contar dos veces la refacturacion).
------------------------------------------------------------------------------*/
    FOR EACH Remision NO-LOCK
        WHERE Remision.FecReg >= dtIni
          AND Remision.FecReg <= dtCorte
          AND Remision.TipoVenta <> 0:

        IF Remision.FecCanc <> ? THEN NEXT.

        FIND FIRST ttVend
             WHERE ttVend.IdVendedor = Remision.Id-Vendedor NO-ERROR.
        IF NOT AVAILABLE ttVend THEN NEXT.

        FIND FIRST ttPeriodo
             WHERE ttPeriodo.Anio = YEAR(Remision.FecReg)
               AND ttPeriodo.Mes  = MONTH(Remision.FecReg) NO-ERROR.
        IF NOT AVAILABLE ttPeriodo THEN NEXT.

        /* Refacturacion ya contada: descarte identico al del reporte */
        IF Remision.NumTicket <> "" OR Remision.FolioFiscAnt <> 0 THEN DO:
            FIND FIRST b-Remision NO-LOCK
                 WHERE b-Remision.FecReg       >= Remision.FecReg - 30
                   AND b-Remision.FecReg       <  TODAY
                   AND b-Remision.FolioFiscAnt <> 0
                   AND ((b-Remision.Id-Remision = Remision.NumTicket
                         AND b-Remision.TipoVenta = 1)
                     OR (b-Remision.FolioFiscAnt = Remision.FolioFiscAnt
                         AND SUBSTRING(b-Remision.Id-Remision,7,1)
                           = SUBSTRING(Remision.Id-Remision,7,1)
                         AND b-Remision.TipoVenta = 2)) NO-ERROR.
            IF AVAILABLE b-Remision THEN NEXT.
        END.

        RUN ubicaCalc (INPUT ttPeriodo.Anio, INPUT ttPeriodo.Mes,
                       INPUT ttVend.IdUbiVta, INPUT Remision.Id-Vendedor).

        ASSIGN ttCalc.NContado = ttCalc.NContado + 1
               ttCalc.TContado = ttCalc.TContado
                               + (Remision.SubTot - Remision.Descuento).
    END.
END PROCEDURE.


PROCEDURE acumulaCredito:
/*------------------------------------------------------------------------------
 Purpose: Credito (Factura) por vendedor y mes de FecReg.
 Notes:   Filtro de cliente del reporte (Id-Cliente >= 12 OR = 3) y
          conversion a pesos con TipoCambio cuando la moneda no es local.
------------------------------------------------------------------------------*/
    FOR EACH Factura NO-LOCK
        WHERE Factura.FecReg >= dtIni
          AND Factura.FecReg <= dtCorte:

        IF Factura.FecCanc <> ? THEN NEXT.
        IF NOT (Factura.Id-Cliente >= 12 OR Factura.Id-Cliente = 3) THEN NEXT.

        FIND FIRST ttVend
             WHERE ttVend.IdVendedor = Factura.Id-Vendedor NO-ERROR.
        IF NOT AVAILABLE ttVend THEN NEXT.

        FIND FIRST ttPeriodo
             WHERE ttPeriodo.Anio = YEAR(Factura.FecReg)
               AND ttPeriodo.Mes  = MONTH(Factura.FecReg) NO-ERROR.
        IF NOT AVAILABLE ttPeriodo THEN NEXT.

        RUN ubicaCalc (INPUT ttPeriodo.Anio, INPUT ttPeriodo.Mes,
                       INPUT ttVend.IdUbiVta, INPUT Factura.Id-Vendedor).

        ASSIGN ttCalc.NCredito = ttCalc.NCredito + 1
               ttCalc.TCredito = ttCalc.TCredito
                               + ((Factura.SubTot - Factura.Descuento)
                                  * (IF Factura.Id-Moneda > 1
                                     THEN Factura.TipoCambio ELSE 1)).
    END.
END PROCEDURE.


PROCEDURE acumulaDevoluciones:
/*------------------------------------------------------------------------------
 Purpose: Devoluciones por vendedor y mes de FecReg de la devolucion.
 Notes:   NDev cuenta RENGLONES de DetDev con importe > 0 (no encabezados),
          igual que el reporte.
------------------------------------------------------------------------------*/
    FOR EACH Devolucion NO-LOCK
        WHERE Devolucion.FecReg  >= dtIni
          AND Devolucion.FecReg  <= dtCorte
          AND Devolucion.VtaCanc  = FALSE
          AND Devolucion.FecCanc  = ?:

        FIND FIRST ttVend
             WHERE ttVend.IdVendedor = Devolucion.Id-Vendedor NO-ERROR.
        IF NOT AVAILABLE ttVend THEN NEXT.

        FIND FIRST ttPeriodo
             WHERE ttPeriodo.Anio = YEAR(Devolucion.FecReg)
               AND ttPeriodo.Mes  = MONTH(Devolucion.FecReg) NO-ERROR.
        IF NOT AVAILABLE ttPeriodo THEN NEXT.

        RUN ubicaCalc (INPUT ttPeriodo.Anio, INPUT ttPeriodo.Mes,
                       INPUT ttVend.IdUbiVta, INPUT Devolucion.Id-Vendedor).

        FOR EACH DetDev OF Devolucion NO-LOCK WHERE DetDev.Importe > 0:
            ASSIGN ttCalc.NDev = ttCalc.NDev + 1
                   ttCalc.TDev = ttCalc.TDev + DetDev.Importe.
        END.
    END.
END PROCEDURE.


PROCEDURE acumulaCancelaciones:
/*------------------------------------------------------------------------------
 Purpose: Cancelaciones RETROACTIVAS: documentos emitidos ANTES del mes y
          cancelados DENTRO del mes; se cargan al mes de la cancelacion.
 Notes:   Es el bloque que obliga a recalcular meses ya cerrados en cada
          corrida: una factura de enero cancelada en agosto cambia el neto
          de agosto. Aqui no se aplica TipoCambio, igual que el reporte.
------------------------------------------------------------------------------*/
    /* --- Remision --------------------------------------------------- */
    FOR EACH Remision NO-LOCK
        WHERE Remision.FecCanc >= dtIni
          AND Remision.FecCanc <= dtCorte:

        FIND FIRST ttVend
             WHERE ttVend.IdVendedor = Remision.Id-Vendedor NO-ERROR.
        IF NOT AVAILABLE ttVend THEN NEXT.

        FIND FIRST ttPeriodo
             WHERE ttPeriodo.Anio = YEAR(Remision.FecCanc)
               AND ttPeriodo.Mes  = MONTH(Remision.FecCanc) NO-ERROR.
        IF NOT AVAILABLE ttPeriodo THEN NEXT.

        /* Solo retroactivas: emitida antes del mes que se esta cargando */
        IF Remision.FecReg >= ttPeriodo.FecIni THEN NEXT.

        RUN ubicaCalc (INPUT ttPeriodo.Anio, INPUT ttPeriodo.Mes,
                       INPUT ttVend.IdUbiVta, INPUT Remision.Id-Vendedor).

        ASSIGN ttCalc.NCanc = ttCalc.NCanc + 1
               ttCalc.TCanc = ttCalc.TCanc
                            + (Remision.SubTot - Remision.Descuento).
    END.

    /* --- Factura ---------------------------------------------------- */
    FOR EACH Factura NO-LOCK
        WHERE Factura.FecCanc >= dtIni
          AND Factura.FecCanc <= dtCorte:

        IF NOT (Factura.Id-Cliente >= 12 OR Factura.Id-Cliente = 3) THEN NEXT.

        FIND FIRST ttVend
             WHERE ttVend.IdVendedor = Factura.Id-Vendedor NO-ERROR.
        IF NOT AVAILABLE ttVend THEN NEXT.

        FIND FIRST ttPeriodo
             WHERE ttPeriodo.Anio = YEAR(Factura.FecCanc)
               AND ttPeriodo.Mes  = MONTH(Factura.FecCanc) NO-ERROR.
        IF NOT AVAILABLE ttPeriodo THEN NEXT.

        IF Factura.FecReg >= ttPeriodo.FecIni THEN NEXT.

        RUN ubicaCalc (INPUT ttPeriodo.Anio, INPUT ttPeriodo.Mes,
                       INPUT ttVend.IdUbiVta, INPUT Factura.Id-Vendedor).

        ASSIGN ttCalc.NCanc = ttCalc.NCanc + 1
               ttCalc.TCanc = ttCalc.TCanc
                            + (Factura.SubTot - Factura.Descuento).
    END.
END PROCEDURE.


PROCEDURE grabaResultado:
/*------------------------------------------------------------------------------
 Purpose: Plancha el resultado: por cada periodo y cada grupo borra el
          detalle anterior, regraba el nuevo y deja MetaGrupo.Real[mes]
          con la suma del TNeto.
 Notes:   Se recorren TODOS los grupos del catalogo, no solo los que
          quedaron con movimiento. Es lo que hace la corrida idempotente:
          un grupo que se quedo en ceros (por ejemplo porque le cancelaron
          todo) pierde sus renglones viejos y su Real[mes] baja a 0. Si
          solo se recorriera lo acumulado, ese grupo conservaria para
          siempre el numero de la corrida anterior.

          Una transaccion por grupo-periodo: cortas, y si una falla no
          arrastra al resto. El calculo ya quedo hecho fuera de
          transaccion, asi que aqui no se sostienen locks mientras se lee.
------------------------------------------------------------------------------*/
    DEFINE VARIABLE dNeto  AS DECIMAL NO-UNDO.
    DEFINE VARIABLE lTiene AS LOGICAL NO-UNDO.

    DEFINE BUFFER b-VtaReal  FOR VtaRealVend.
    DEFINE BUFFER b-MetaGrupo FOR MetaGrupo.

    FOR EACH ttPeriodo:
        FOR EACH UbiVta NO-LOCK:

            ASSIGN dNeto  = 0
                   lTiene = FALSE.

            Graba:
            DO TRANSACTION ON ERROR UNDO Graba, LEAVE Graba:

                /* 1) Fuera el detalle anterior del grupo-periodo */
                FOR EACH b-VtaReal EXCLUSIVE-LOCK
                    WHERE b-VtaReal.Id-UbiVta = UbiVta.Id-UbiVta
                      AND b-VtaReal.Anio      = ttPeriodo.Anio
                      AND b-VtaReal.Mes       = ttPeriodo.Mes:
                    DELETE b-VtaReal.
                    ASSIGN iBorrados = iBorrados + 1.
                END.

                /* 2) Detalle nuevo. Solo vendedores con movimiento de
                      venta o devolucion: mismo criterio con que el
                      reporte lista renglones y arma el total del grupo
                      (ver nota (b) del encabezado). */
                FOR EACH ttCalc
                    WHERE ttCalc.Anio     = ttPeriodo.Anio
                      AND ttCalc.Mes      = ttPeriodo.Mes
                      AND ttCalc.IdUbiVta = UbiVta.Id-UbiVta:

                    IF ttCalc.NContado = 0
                       AND ttCalc.NCredito = 0
                       AND ttCalc.NDev = 0 THEN NEXT.

                    CREATE b-VtaReal.
                    ASSIGN
                        b-VtaReal.Id-UbiVta   = ttCalc.IdUbiVta
                        b-VtaReal.Anio        = ttCalc.Anio
                        b-VtaReal.Mes         = ttCalc.Mes
                        b-VtaReal.Id-Vendedor = ttCalc.IdVendedor
                        b-VtaReal.FecIni      = ttPeriodo.FecIni
                        b-VtaReal.FecFin      = ttPeriodo.FecFin
                        b-VtaReal.NContado    = ttCalc.NContado
                        b-VtaReal.TContado    = ttCalc.TContado
                        b-VtaReal.NCredito    = ttCalc.NCredito
                        b-VtaReal.TCredito    = ttCalc.TCredito
                        b-VtaReal.NDev        = ttCalc.NDev
                        b-VtaReal.TDev        = ttCalc.TDev
                        b-VtaReal.NCanc       = ttCalc.NCanc
                        b-VtaReal.TCanc       = ttCalc.TCanc
                        b-VtaReal.TNeto       = (ttCalc.TContado + ttCalc.TCredito)
                                              - ttCalc.TDev - ttCalc.TCanc
                        b-VtaReal.FecAct      = TODAY
                        b-VtaReal.HorAct      = TIME.

                    ASSIGN dNeto    = dNeto + b-VtaReal.TNeto
                           lTiene   = TRUE
                           iRenglon = iRenglon + 1.
                    RELEASE b-VtaReal.
                END.

                /* 3) Real del mes en el encabezado del grupo. Se escribe
                      SIEMPRE, aunque el mes quede en 0: es la unica forma
                      de que una corrida posterior corrija hacia abajo. */
                FIND FIRST b-MetaGrupo
                     WHERE b-MetaGrupo.Id-UbiVta = UbiVta.Id-UbiVta
                       AND b-MetaGrupo.Anio      = ttPeriodo.Anio
                     EXCLUSIVE-LOCK NO-WAIT NO-ERROR.

                IF LOCKED b-MetaGrupo THEN UNDO Graba, LEAVE Graba.

                IF NOT AVAILABLE b-MetaGrupo THEN DO:
                    CREATE b-MetaGrupo.
                    ASSIGN b-MetaGrupo.Id-UbiVta = UbiVta.Id-UbiVta
                           b-MetaGrupo.Anio      = ttPeriodo.Anio.
                    /* Presup[] queda en 0: la meta la captura el usuario */
                END.

                ASSIGN b-MetaGrupo.Real[ttPeriodo.Mes] = dNeto
                       b-MetaGrupo.FecReal[ttPeriodo.Mes] = ttPeriodo.FecFin.
                RELEASE b-MetaGrupo.
            END. /* TRANSACTION */

            /* Gran total de venta real grabada (para el correo de aviso) */
            ASSIGN dTotReal = dTotReal + dNeto.
        END.
    END.
END PROCEDURE.


PROCEDURE tomaLock:
/*------------------------------------------------------------------------------
 Purpose: Toma el candado de corrida unica. Devuelve FALSE si ya hay una
          corrida activa (candado con menos de 3 horas de antiguedad); en ese
          caso el llamador NO debe procesar ni tocar el candado ajeno. Un
          candado mas viejo se considera de una corrida que murio y se reutiliza
          (auto-recuperacion: la corrida diaria no queda bloqueada para siempre).
 Notes:   3 horas > 1 hora de corrida y < 24 horas de cadencia diaria. La
          ventana entre el chequeo y la creacion es de milisegundos: la primera
          corrida crea el candado apenas arranca, asi que reintentos que llegan
          segundos/minutos despues lo encuentran y se ignoran.
------------------------------------------------------------------------------*/
    DEFINE OUTPUT PARAMETER pTomo AS LOGICAL NO-UNDO INITIAL FALSE.
    DEFINE VARIABLE iEdad AS INTEGER NO-UNDO.

    FILE-INFO:FILE-NAME = cLockFile.
    IF FILE-INFO:FULL-PATHNAME <> ? THEN DO:
        ASSIGN iEdad = (TODAY - FILE-INFO:FILE-MOD-DATE) * 86400
                     + (TIME - FILE-INFO:FILE-MOD-TIME).
        /* Candado fresco: hay otra corrida en proceso, no correr */
        IF iEdad >= 0 AND iEdad < 10800 THEN RETURN.
    END.

    /* Crear/refrescar el candado con la marca de esta corrida */
    OUTPUT TO VALUE(cLockFile) NO-CONVERT.
    PUT UNFORMATTED "metagrupo-real corriendo desde "
        + STRING(TODAY, "99/99/9999") + " " + STRING(TIME, "HH:MM:SS") SKIP.
    OUTPUT CLOSE.
    OS-COMMAND SILENT VALUE("chmod 777 " + cLockFile).
    ASSIGN pTomo = TRUE.

    CATCH e AS Progress.Lang.Error:
        /* Ante cualquier duda tomando el candado, NO correr (evita duplicar) */
        ASSIGN pTomo = FALSE.
    END CATCH.
END PROCEDURE.


PROCEDURE liberaLock:
/*------------------------------------------------------------------------------
 Purpose: Libera el candado de corrida unica al terminar (bien o con error).
------------------------------------------------------------------------------*/
    OS-DELETE VALUE(cLockFile) NO-ERROR.
END PROCEDURE.


PROCEDURE enviaCorreoEjecucion:
/*------------------------------------------------------------------------------
 Purpose: Correo de aviso de que la corrida del batch termino, con el resumen
          de lo procesado (anios, corte, periodos, renglones, reemplazos, total
          real grabado y duracion) para revisar de un vistazo que todo quedo
          bien. NO critico: cualquier error se loguea y no tumba la corrida.
 Notes:   Se envia con programas/correo01_rest.p (recibe la RUTA del HTML en
          disco). Sigue la regla de correos HTML: bloque estatico, luego filas
          dinamicas (LONGCHAR en asignacion aparte), luego cierre/footer.
------------------------------------------------------------------------------*/
    DEFINE VARIABLE cHTML     AS LONGCHAR  NO-UNDO.
    DEFINE VARIABLE cFilas    AS LONGCHAR  NO-UNDO.
    DEFINE VARIABLE cAsunto   AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cRutaHTML AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cFecFin   AS CHARACTER NO-UNDO.
    DEFINE VARIABLE cDuracion AS CHARACTER NO-UNDO.
    DEFINE VARIABLE iVend     AS INTEGER   NO-UNDO.
    DEFINE VARIABLE lOk       AS LOGICAL   NO-UNDO.

    ASSIGN cFecFin   = STRING(TODAY, "99/99/9999") + " " + STRING(TIME, "HH:MM:SS")
           cDuracion = TRIM(STRING(ETIME / 1000, ">>>,>>9.9")) + " seg".

    FOR EACH ttVend NO-LOCK:
        ASSIGN iVend = iVend + 1.
    END.

    /* 1) HTML estatico: header + resumen + apertura de tabla de periodos */
    cHTML =
      '<!DOCTYPE html><html><head>' +
      '<meta http-equiv="Content-Type" content="text/html; charset=iso-8859-1" />' +
      '<title>metagrupo-real</title></head>' +
      '<body style="margin:0;padding:0;background-color:#f4f4f4;font-family:Arial,sans-serif;">' +
      '<table width="100%" cellpadding="0" cellspacing="0" border="0" style="background-color:#f4f4f4;padding:20px 0;"><tr><td align="center">' +
      '<table width="640" cellpadding="0" cellspacing="0" border="0" style="background-color:#ffffff;">' +
      '<tr><td style="background-color:#0d6efd;padding:25px;text-align:center;">' +
      '<h1 style="margin:0;color:#ffffff;font-size:20px;">VENTA REAL POR GRUPO - CORRIDA OK</h1>' +
      '<p style="margin:8px 0 0 0;color:#ffffff;font-size:13px;">Proceso batch metagrupo-real | Sistema ADOSA</p>' +
      '</td></tr>' +
      '<tr><td style="padding:25px;">' +
      '<table width="100%" cellpadding="4" cellspacing="0" border="0" style="font-size:13px;color:#333333;margin-bottom:18px;">' +
      '<tr><td width="42%"><strong>Anios calculados:</strong></td><td>'
          + STRING(iAnioBase - iAnios + 1) + " a " + STRING(iAnioBase) + '</td></tr>' +
      '<tr><td><strong>Fecha de corte:</strong></td><td>' + STRING(dtCorte, "99/99/9999") + '</td></tr>' +
      '<tr><td><strong>Periodos recalculados:</strong></td><td>' + STRING(iPeriodos) + '</td></tr>' +
      '<tr><td><strong>Vendedores mapeados:</strong></td><td>' + STRING(iVend) + '</td></tr>' +
      '<tr><td><strong>Renglones de detalle:</strong></td><td>' + STRING(iRenglon) + '</td></tr>' +
      '<tr><td><strong>Renglones reemplazados:</strong></td><td>' + STRING(iBorrados) + '</td></tr>' +
      '<tr><td><strong>Total venta real grabada:</strong></td><td><strong>'
          + STRING(dTotReal, "$>>>,>>>,>>>,>>9.99") + '</strong></td></tr>' +
      '<tr><td><strong>Inicio:</strong></td><td>' + cFecIni + '</td></tr>' +
      '<tr><td><strong>Fin:</strong></td><td>' + cFecFin + '</td></tr>' +
      '<tr><td><strong>Duracion:</strong></td><td>' + cDuracion + '</td></tr>' +
      '</table>' +
      '<table width="100%" cellpadding="6" cellspacing="0" border="1" style="border-collapse:collapse;font-size:12px;color:#333333;">' +
      '<thead><tr style="background-color:#f0f0f0;">' +
      '<th align="left">Anio</th><th align="left">Mes</th>' +
      '<th align="left">Desde</th><th align="left">Hasta</th>' +
      '</tr></thead><tbody>'.

    /* 2) Filas dinamicas: un renglon por periodo recalculado */
    FOR EACH ttPeriodo NO-LOCK BY ttPeriodo.Anio BY ttPeriodo.Mes:
        cFilas = cFilas +
            '<tr>' +
            '<td>' + STRING(ttPeriodo.Anio) + '</td>' +
            '<td>' + STRING(ttPeriodo.Mes, "99") + '</td>' +
            '<td>' + STRING(ttPeriodo.FecIni, "99/99/9999") + '</td>' +
            '<td>' + STRING(ttPeriodo.FecFin, "99/99/9999") + '</td>' +
            '</tr>'.
    END.
    cHTML = cHTML + cFilas.

    /* 3) Cierre de tabla + footer */
    cHTML = cHTML +
      '</tbody></table>' +
      '</td></tr>' +
      '<tr><td style="background-color:#f8f9fa;padding:18px;text-align:center;border-top:1px solid #eeeeee;">' +
      '<p style="margin:0;font-size:11px;color:#666666;">ABASTECEDORA DE OFICINAS SA DE CV.</p>' +
      '<p style="margin:5px 0 0 0;font-size:11px;color:#999999;">Mensaje automatico de la corrida nocturna. No responder.</p>' +
      '</td></tr></table></td></tr></table></body></html>'.

    /* Guardar HTML en disco y enviar */
    ASSIGN cRutaHTML = "/usr3/tmp/metareal_"
                       + STRING(TODAY, "99999999") + "_"
                       + REPLACE(STRING(TIME, "HH:MM:SS"), ":", "") + ".html"
           cAsunto   = "metagrupo-real corrida OK - corte " + STRING(dtCorte, "99/99/9999")
                       + " (" + STRING(iPeriodos) + " periodos)".
    COPY-LOB FROM cHTML TO FILE cRutaHTML NO-ERROR.
    OS-COMMAND SILENT VALUE("chmod 777 " + cRutaHTML).

    RUN programas/correo01_rest.p (
        INPUT cCorreoAviso, /* TO       */
        INPUT "",           /* ReplyTo  */
        INPUT "",           /* CC       */
        INPUT "",           /* BCC      */
        INPUT "",           /* Adjuntos (nombres) */
        INPUT "",           /* Adjuntos (rutas)   */
        INPUT cAsunto,      /* Asunto   */
        INPUT cRutaHTML,    /* Ruta del HTML */
        OUTPUT lOk).

    CATCH e AS Progress.Lang.Error:
        RUN escribeLog (INPUT "ERROR enviaCorreoEjecucion: " + e:GetMessage(1)).
    END CATCH.
END PROCEDURE.


PROCEDURE escribeLog:
/*------------------------------------------------------------------------------
 Purpose: Bitacora de la corrida (no critica: si el log no esta habilitado
          el CATCH se lo traga y la corrida sigue).
------------------------------------------------------------------------------*/
    DEFINE INPUT PARAMETER pMsg AS CHARACTER NO-UNDO.

    LOG-MANAGER:WRITE-MESSAGE(pMsg, "METAREAL").

    CATCH e AS Progress.Lang.Error:
    END CATCH.
END PROCEDURE.
