Attribute VB_Name = "Paver_Visi_Hotkey"
'==============================================================================
' Paver_Visi_Hotkey.bas — Hotkey VBA para import VISI → PaverBD 100% automático
'
' V510 (2026-05-27) PaverOS Engineering.
'
' INSTALACION (una vez):
'   1. VISI → Tools → VBA Editor (Alt+F11).
'   2. File → Import File → seleccionar este .bas.
'   3. Cerrar editor.
'   4. VISI → Tools → Customize → Keyboard → Categoria: Macros.
'      Asignar tecla: Ctrl+Shift+P → Paver_Visi_Hotkey_ImportToPaverBD.
'
' USO:
'   1. Abrir archivo .wkf del troquel en VISI.
'   2. Pulsar Ctrl+Shift+P.
'   3. La macro escribe trigger JSON en
'      F:\PaverOS\storage\visi\trigger\visi_import_<timestamp>.json
'      con la ruta del .wkf activo.
'   4. Backend worker `visi_trigger_worker` (polling cada 1s) detecta el
'      trigger, crea job en BD, ejecuta extract+adapt, devuelve job_id.
'   5. Abrir frontend http://localhost:3001/ingenieria/import-visi para
'      ver el preview y confirmar.
'
' ARQUITECTURA (sin HTTP ni auth):
'   VBA → file trigger → worker Python → pipeline interno → BD → frontend UI.
'
' NO escribe en BD directamente. NO requiere credenciales en VBA. Audit log
' marca source = "vba-hotkey".
'==============================================================================

Option Explicit

' --- Configuracion ---
Private Const TRIGGER_DIR As String = "F:\PaverOS\storage\visi\trigger"
Private Const STRICT_POSICION As Boolean = True  ' True: requiere Posicion Recanvis explicita.

'==============================================================================
' Hotkey principal: pulsar Ctrl+Shift+P en VISI con .wkf activo.
'==============================================================================
Public Sub Paver_Visi_Hotkey_ImportToPaverBD()
    On Error GoTo ErrorHandler

    ' 1. Detectar archivo .wkf activo en VISI.
    Dim wkfPath As String
    wkfPath = GetActiveWkfPath()
    If wkfPath = "" Then
        MsgBox "No hay archivo .wkf activo en VISI. Abre el troquel primero.", _
               vbExclamation, "PaverBD VISI Import"
        Exit Sub
    End If

    ' 2. Validar existencia.
    If Dir(wkfPath) = "" Then
        MsgBox "Archivo no encontrado en disco:" & vbCrLf & wkfPath, _
               vbCritical, "PaverBD VISI Import"
        Exit Sub
    End If

    ' 3. Construir trigger JSON.
    Dim timestamp As String
    timestamp = Format(Now, "yyyymmddhhnnss")

    Dim triggerFilename As String
    triggerFilename = "visi_import_" & timestamp & ".json"

    Dim triggerPath As String
    triggerPath = TRIGGER_DIR & "\" & triggerFilename

    ' 4. Asegurar directorio existe.
    EnsureDir TRIGGER_DIR

    ' 5. Escribir JSON.
    Dim jsonContent As String
    jsonContent = BuildTriggerJson(wkfPath, timestamp)

    WriteTextFile triggerPath, jsonContent

    ' 6. Confirmar al usuario.
    Dim msg As String
    msg = "Trigger creado:" & vbCrLf & triggerPath & vbCrLf & vbCrLf & _
          "El backend procesara en 1-2 segundos." & vbCrLf & _
          "Abre http://localhost:3001/ingenieria/import-visi para confirmar."
    MsgBox msg, vbInformation, "PaverBD VISI Import — OK"

    Exit Sub

ErrorHandler:
    MsgBox "Error: " & Err.Description & vbCrLf & "(Err " & Err.Number & ")", _
           vbCritical, "PaverBD VISI Import"
End Sub

'==============================================================================
' Detectar archivo .wkf activo en VISI Hexagon.
'==============================================================================
Private Function GetActiveWkfPath() As String
    On Error Resume Next
    Dim visi As Object
    Set visi = GetObject(, "VISICAD.VISIApplication")

    If visi Is Nothing Then
        ' Fallback: pedir al usuario.
        GetActiveWkfPath = InputBox( _
            "No se detectó instancia VISI activa." & vbCrLf & _
            "Introduce ruta absoluta del .wkf manualmente:", _
            "PaverBD VISI Import", "F:\PaverOS\storage\visi\projects\")
        Exit Function
    End If

    ' Estrategia A: VISI 2025.2 GetCurrentFileName().
    Dim p As String
    p = ""
    On Error Resume Next
    p = visi.GetCurrentFileName()
    On Error GoTo 0

    ' Estrategia B: si A falla, usar visi.ActiveDocument.FullName.
    If p = "" Then
        On Error Resume Next
        p = visi.ActiveDocument.FullName
        On Error GoTo 0
    End If

    ' Estrategia C: si B falla, pedir al usuario.
    If p = "" Then
        p = InputBox( _
            "No se pudo detectar archivo activo automáticamente." & vbCrLf & _
            "Introduce ruta absoluta del .wkf:", _
            "PaverBD VISI Import", "F:\PaverOS\storage\visi\projects\")
    End If

    GetActiveWkfPath = p
End Function

'==============================================================================
' Construye JSON trigger (escape minimal).
'==============================================================================
Private Function BuildTriggerJson(wkfPath As String, timestamp As String) As String
    Dim strict As String
    If STRICT_POSICION Then strict = "true" Else strict = "false"

    BuildTriggerJson = _
        "{" & vbCrLf & _
        "  ""wkf_path"": """ & JsonEscape(wkfPath) & """," & vbCrLf & _
        "  ""die_number_override"": null," & vbCrLf & _
        "  ""strict_posicion"": " & strict & "," & vbCrLf & _
        "  ""source"": ""vba-hotkey""," & vbCrLf & _
        "  ""triggered_at"": """ & timestamp & """" & vbCrLf & _
        "}"
End Function

'==============================================================================
' Escapar comillas y backslash para JSON.
'==============================================================================
Private Function JsonEscape(s As String) As String
    Dim r As String
    r = Replace(s, "\", "\\")
    r = Replace(r, """", "\""")
    JsonEscape = r
End Function

'==============================================================================
' Crear directorio si no existe.
'==============================================================================
Private Sub EnsureDir(dirPath As String)
    Dim fso As Object
    Set fso = CreateObject("Scripting.FileSystemObject")
    If Not fso.FolderExists(dirPath) Then
        fso.CreateFolder dirPath
    End If
End Sub

'==============================================================================
' Escribir texto a archivo UTF-8.
'==============================================================================
Private Sub WriteTextFile(filePath As String, content As String)
    Dim stream As Object
    Set stream = CreateObject("ADODB.Stream")
    stream.Type = 2  ' Text
    stream.Charset = "utf-8"
    stream.Open
    stream.WriteText content
    stream.SaveToFile filePath, 2  ' adSaveCreateOverWrite
    stream.Close
End Sub
