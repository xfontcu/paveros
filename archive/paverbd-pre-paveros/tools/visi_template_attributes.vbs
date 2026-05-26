' ============================================================================
' PaverBD — Template de Atributos para Componentes VISI
' ============================================================================
' Este script VBS se ejecuta dentro de VISI como macro.
' Recorre todos los bodies del modelo abierto y solicita rellenar
' los atributos estandar de PaverBD para cada componente.
'
' USO: En VISI -> Herramientas -> Macro -> Ejecutar -> seleccionar este archivo
'
' Los atributos se guardan como User Attributes del body y se exportan
' automaticamente en el WKF para que PaverBD los importe.
' ============================================================================

Option Explicit

' Atributos obligatorios
Const ATTR_POSITION = "PaverBD_PositionCode"      ' 1110, 1210, 3100...
Const ATTR_COMP_TYPE = "PaverBD_ComponentType"     ' punzon_corte, matriz_corte, placa_base...
Const ATTR_MATERIAL = "PaverBD_Material"           ' 1.2379, F-521, K-340...
Const ATTR_HARDNESS = "PaverBD_Hardness"           ' 60 HRC, 58 HRC...
Const ATTR_QUANTITY = "PaverBD_Quantity"            ' 4, 2, 1...

' Atributos recomendados
Const ATTR_TREATMENT = "PaverBD_Treatment"         ' Temple+Revenido, Nitruracion...
Const ATTR_COATING = "PaverBD_Coating"             ' TiN, AlCrN, DLC, ninguno...
Const ATTR_MAX_STROKES = "PaverBD_MaxStrokes"      ' 500000
Const ATTR_SHARP_INTERVAL = "PaverBD_SharpInterval"' 50000
Const ATTR_MAX_SHARPS = "PaverBD_MaxSharpenings"   ' 10
Const ATTR_SUPPLIER = "PaverBD_Supplier"           ' Fabricado / FIBRO / DADCO...
Const ATTR_REVISION = "PaverBD_Revision"           ' -- (original), 00, 01...
Const ATTR_STD_REF = "PaverBD_StandardRef"         ' FIBRO 2021.12.030

Sub Main()
    Dim vApp
    Set vApp = CreateObject("VISI.Application")

    If vApp Is Nothing Then
        MsgBox "No se puede conectar con VISI. Asegurate de que VISI esta abierto.", vbCritical, "PaverBD"
        Exit Sub
    End If

    Dim doc
    Set doc = vApp.ActiveDocument

    If doc Is Nothing Then
        MsgBox "No hay ningun documento abierto en VISI.", vbCritical, "PaverBD"
        Exit Sub
    End If

    Dim bodies
    Set bodies = doc.Bodies

    If bodies.Count = 0 Then
        MsgBox "El documento no tiene bodies/componentes.", vbWarning, "PaverBD"
        Exit Sub
    End If

    Dim result
    result = MsgBox("PaverBD Template de Atributos" & vbCrLf & vbCrLf & _
        "Se van a revisar " & bodies.Count & " componentes." & vbCrLf & _
        "Para cada uno se solicitaran los atributos obligatorios." & vbCrLf & vbCrLf & _
        "Atributos obligatorios:" & vbCrLf & _
        "  - Codigo Posicion (1110, 1210, 3100...)" & vbCrLf & _
        "  - Tipo Componente (punzon_corte, matriz_corte...)" & vbCrLf & _
        "  - Material (1.2379, F-521, K-340...)" & vbCrLf & _
        "  - Dureza (60 HRC, 58 HRC...)" & vbCrLf & _
        "  - Cantidad (4, 2, 1...)" & vbCrLf & _
        "  - Tratamiento Termico (Temple+Revenido, ninguno...)" & vbCrLf & _
        "  - Recubrimiento (TiN, AlCrN, ninguno...)" & vbCrLf & _
        "  - Version (-- original, 00, 01...)" & vbCrLf & vbCrLf & _
        "Continuar?", vbYesNo + vbQuestion, "PaverBD")

    If result = vbNo Then Exit Sub

    ' Listas de valores validos para dropdowns
    Dim validTypes
    validTypes = Array("punzon_corte", "matriz_corte", "punzon_forma", "matriz_forma", _
        "placa_base", "placa_guia", "placa_pisadora", "columna_guia", "casquillo", _
        "inserto", "cuchilla", "muelle", "expulsor", "elevador", "tornillo", _
        "portapunzon", "sufridera", "pieza_generica", "comprado")

    Dim validCoatings
    validCoatings = Array("ninguno", "TiN", "AlCrN", "TiCN", "DLC", "CrN", "TiAlN", "AlTiN")

    Dim validTreatments
    validTreatments = Array("ninguno", "Temple+Revenido", "Nitruracion", "Cementacion", _
        "Temple al vacio", "Criogenico")

    Dim count, skipped
    count = 0
    skipped = 0

    Dim i, body
    For i = 1 To bodies.Count
        Set body = bodies.Item(i)

        ' Check if already has PaverBD attributes
        Dim existingPos
        On Error Resume Next
        existingPos = body.GetUserAttribute(ATTR_POSITION)
        On Error GoTo 0

        If existingPos <> "" Then
            Dim overwrite
            overwrite = MsgBox("El componente '" & body.Name & "' ya tiene atributos PaverBD:" & vbCrLf & _
                "  Posicion: " & existingPos & vbCrLf & vbCrLf & _
                "Sobreescribir?", vbYesNoCancel + vbQuestion, "PaverBD - " & body.Name)
            If overwrite = vbCancel Then Exit Sub
            If overwrite = vbNo Then
                skipped = skipped + 1
                GoTo NextBody
            End If
        End If

        ' === OBLIGATORIOS ===

        ' Position Code
        Dim posCode
        posCode = InputBox("POSICION del componente:" & vbCrLf & vbCrLf & _
            "Ejemplos: 1110 (punzon corte), 1210 (matriz corte)," & vbCrLf & _
            "3100 (placa base), 3200 (placa guia)," & vbCrLf & _
            "1111, 1112... (variantes)", _
            "PaverBD - " & body.Name & " (" & i & "/" & bodies.Count & ")", _
            existingPos)
        If posCode = "" Then
            skipped = skipped + 1
            GoTo NextBody
        End If

        ' Component Type
        Dim compType
        compType = InputBox("TIPO de componente:" & vbCrLf & vbCrLf & _
            "Valores validos:" & vbCrLf & _
            "punzon_corte, matriz_corte, punzon_forma, matriz_forma," & vbCrLf & _
            "placa_base, placa_guia, placa_pisadora, columna_guia," & vbCrLf & _
            "inserto, cuchilla, muelle, expulsor, comprado", _
            "PaverBD - " & body.Name, "punzon_corte")
        If compType = "" Then compType = "pieza_generica"

        ' Material
        Dim material
        material = InputBox("MATERIAL:" & vbCrLf & vbCrLf & _
            "Ejemplos: 1.2379, F-521, K-340, F-114," & vbCrLf & _
            "DIN 1.2343, Vanadis 23, Calmax", _
            "PaverBD - " & body.Name, "1.2379")
        If material = "" Then material = "sin_definir"

        ' Hardness
        Dim hardness
        hardness = InputBox("DUREZA:" & vbCrLf & vbCrLf & _
            "Ejemplos: 60 HRC, 58 HRC, 62 HRC, sin_tt", _
            "PaverBD - " & body.Name, "60 HRC")
        If hardness = "" Then hardness = "sin_definir"

        ' Quantity
        Dim quantity
        quantity = InputBox("CANTIDAD en el troquel:" & vbCrLf & vbCrLf & _
            "Cuantas unidades de este componente lleva el troquel?", _
            "PaverBD - " & body.Name, "1")
        If quantity = "" Then quantity = "1"

        ' === OBLIGATORIOS (cont.) ===
        Dim treatment, coating, revision, maxStrokes, sharpInterval, maxSharps, supplier

        ' Tratamiento Termico - OBLIGATORIO
        treatment = InputBox("TRATAMIENTO TERMICO (obligatorio):" & vbCrLf & vbCrLf & _
            "Valores: Temple+Revenido, Nitruracion, Cementacion," & vbCrLf & _
            "Temple al vacio, Criogenico, ninguno", _
            "PaverBD - " & body.Name, "Temple+Revenido")
        If treatment = "" Then treatment = "ninguno"

        ' Recubrimiento - OBLIGATORIO
        coating = InputBox("RECUBRIMIENTO (obligatorio):" & vbCrLf & vbCrLf & _
            "Valores: TiN, AlCrN, TiCN, DLC, CrN, TiAlN, ninguno", _
            "PaverBD - " & body.Name, "ninguno")
        If coating = "" Then coating = "ninguno"

        ' Version - OBLIGATORIO (-- si es original)
        revision = InputBox("VERSION / REVISION (obligatorio):" & vbCrLf & vbCrLf & _
            "-- = pieza original (sin modificaciones)" & vbCrLf & _
            "00 = primera modificacion" & vbCrLf & _
            "01 = segunda modificacion" & vbCrLf & _
            "etc.", _
            "PaverBD - " & body.Name, "--")
        If revision = "" Then revision = "--"

        maxStrokes = InputBox("GOLPES MAXIMOS vida util (opcional):" & vbCrLf & _
            "Ejemplo: 500000", _
            "PaverBD - " & body.Name, "500000")

        sharpInterval = InputBox("INTERVALO AFILADO golpes (opcional):" & vbCrLf & _
            "Ejemplo: 50000", _
            "PaverBD - " & body.Name, "50000")

        maxSharps = InputBox("MAX AFILADOS (opcional):" & vbCrLf & _
            "Ejemplo: 10", _
            "PaverBD - " & body.Name, "10")

        supplier = InputBox("PROVEEDOR (opcional):" & vbCrLf & _
            "Fabricado (interno) o nombre proveedor (FIBRO, DADCO...)", _
            "PaverBD - " & body.Name, "Fabricado")

        ' === GUARDAR ATRIBUTOS ===
        On Error Resume Next
        body.SetUserAttribute ATTR_POSITION, CStr(posCode)
        body.SetUserAttribute ATTR_COMP_TYPE, CStr(compType)
        body.SetUserAttribute ATTR_MATERIAL, CStr(material)
        body.SetUserAttribute ATTR_HARDNESS, CStr(hardness)
        body.SetUserAttribute ATTR_QUANTITY, CStr(quantity)
        body.SetUserAttribute ATTR_TREATMENT, CStr(treatment)
        body.SetUserAttribute ATTR_COATING, CStr(coating)
        body.SetUserAttribute ATTR_REVISION, CStr(revision)
        body.SetUserAttribute ATTR_MAX_STROKES, CStr(maxStrokes)
        body.SetUserAttribute ATTR_SHARP_INTERVAL, CStr(sharpInterval)
        body.SetUserAttribute ATTR_MAX_SHARPS, CStr(maxSharps)
        body.SetUserAttribute ATTR_SUPPLIER, CStr(supplier)
        On Error GoTo 0

        count = count + 1

NextBody:
    Next i

    ' Resumen
    MsgBox "PaverBD Template completado:" & vbCrLf & vbCrLf & _
        "  Componentes procesados: " & count & vbCrLf & _
        "  Componentes saltados: " & skipped & vbCrLf & vbCrLf & _
        "Guarda el archivo WKF para que PaverBD pueda importar" & vbCrLf & _
        "los componentes con todos sus atributos.", _
        vbInformation, "PaverBD"

End Sub

' Auto-ejecutar
Call Main
