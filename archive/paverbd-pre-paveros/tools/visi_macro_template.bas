'==============================================================================
' VISI VBA Macro Template — PaverBD Bridge
' FILE: visi_macro_template.bas
' PURPOSE: Extract geometry data from the active VISI model and POST
'          to the PaverBD API endpoint POST /api/engineering-workflow/visi-import-component
'
' *** TEMPLATE — REQUIRES ADAPTATION ***
' This file shows the STRUCTURE of a VISI VBA macro. The exact VISI API
' calls (VISIAssembly, VISIGeometry, etc.) depend on the VISI version
' installed (e.g., VISI 2025.2, VISI 2024.1). Consult the VISI VBA
' Reference Guide for your specific version.
'
' VISI API versions vary significantly between releases. The COM object
' names, method signatures, and property names shown here are ILLUSTRATIVE
' and must be verified against your installed VISI version's type library.
'
' Date: 2026-04-06
' Author: PaverBD Engineering Team
'==============================================================================

Option Explicit

' --- Configuration ---
Private Const PAVERBD_API_URL As String = "http://127.0.0.1:8010/api/engineering-workflow/visi-import-component"
Private Const API_TIMEOUT_MS As Long = 30000

'==============================================================================
' Main entry point: called from VISI menu or toolbar button
'==============================================================================
Public Sub PaverBD_ExportComponent()
    On Error GoTo ErrorHandler

    ' 1. Get active VISI document/assembly
    ' NOTE: Replace with actual VISI API calls for your version.
    ' Typical VISI COM objects: VISIApplication, VISIDocument, VISIAssembly

    Dim visiApp As Object  ' VISIApplication or similar
    Dim visiDoc As Object  ' Active document

    ' --- ADAPT THIS SECTION TO YOUR VISI VERSION ---
    ' Set visiApp = GetObject(, "VISI.Application")  ' VISI 2024+
    ' Set visiDoc = visiApp.ActiveDocument
    ' If visiDoc Is Nothing Then
    '     MsgBox "No active VISI model open.", vbExclamation, "PaverBD"
    '     Exit Sub
    ' End If

    ' 2. Extract die code from the file name or project properties
    Dim dieCode As String
    dieCode = ExtractDieCode()
    If dieCode = "" Then
        dieCode = InputBox("Enter die code (troquel reference):", "PaverBD - Die Code")
        If dieCode = "" Then Exit Sub
    End If

    ' 3. Get the selected component or active body
    Dim componentName As String
    Dim materialGrade As String
    Dim hardnessHRC As Variant  ' Variant to allow Null
    Dim bboxX As Double, bboxY As Double, bboxZ As Double
    Dim weightKg As Double

    ' --- ADAPT: Extract component name ---
    ' componentName = visiDoc.ActiveBody.Name
    ' Or from selection:
    ' componentName = visiApp.Selection.Item(1).Name
    componentName = InputBox("Component name (position code):", "PaverBD", "PUNZON-01")
    If componentName = "" Then Exit Sub

    ' --- ADAPT: Extract material from VISI material assignment ---
    ' Dim matProp As Object
    ' Set matProp = visiDoc.ActiveBody.Material
    ' materialGrade = matProp.Grade  ' e.g., "1.2379"
    materialGrade = InputBox("Material grade (e.g., 1.2379):", "PaverBD", "1.2379")
    If materialGrade = "" Then Exit Sub

    ' --- ADAPT: Extract hardness (may not be available in VISI) ---
    Dim hardnessStr As String
    hardnessStr = InputBox("Hardness HRC (leave empty if unknown):", "PaverBD", "")
    If hardnessStr = "" Then
        hardnessHRC = Null
    Else
        hardnessHRC = CDbl(hardnessStr)
    End If

    ' 4. Calculate bounding box
    ' --- ADAPT THIS TO YOUR VISI VERSION ---
    ' The bounding box calculation depends on VISI's geometry API.
    ' Common approaches:
    '   a) VISIGeometry.BoundingBox method
    '   b) Body.GetBoundingBox(xMin, yMin, zMin, xMax, yMax, zMax)
    '   c) MeasureTool.BBox

    ' Dim bbox As Object  ' VISIBoundingBox or similar
    ' Set bbox = visiDoc.ActiveBody.GetBoundingBox()
    ' bboxX = bbox.XMax - bbox.XMin
    ' bboxY = bbox.YMax - bbox.YMin
    ' bboxZ = bbox.ZMax - bbox.ZMin

    ' Alternative using VISI Measure:
    ' Dim measure As Object
    ' Set measure = visiApp.CreateMeasureTool()
    ' measure.SetBody visiDoc.ActiveBody
    ' Dim xMin As Double, yMin As Double, zMin As Double
    ' Dim xMax As Double, yMax As Double, zMax As Double
    ' measure.GetBoundingBox xMin, yMin, zMin, xMax, yMax, zMax
    ' bboxX = Abs(xMax - xMin)
    ' bboxY = Abs(yMax - yMin)
    ' bboxZ = Abs(zMax - zMin)

    ' FALLBACK: Manual input for testing
    bboxX = CDbl(InputBox("Bounding Box X (mm):", "PaverBD", "150"))
    bboxY = CDbl(InputBox("Bounding Box Y (mm):", "PaverBD", "100"))
    bboxZ = CDbl(InputBox("Bounding Box Z (mm):", "PaverBD", "80"))

    ' 5. Calculate weight
    ' --- ADAPT: Use VISI volume calculation ---
    ' Dim volume_mm3 As Double
    ' volume_mm3 = visiDoc.ActiveBody.Volume  ' in mm^3
    ' Dim density As Double
    ' density = matProp.Density  ' kg/mm^3 or g/cm^3
    ' weightKg = (volume_mm3 * density) / 1000000  ' convert to kg

    ' Or use VISI mass properties:
    ' weightKg = visiDoc.ActiveBody.MassProperties.Mass / 1000  ' g -> kg

    ' FALLBACK: Manual input
    weightKg = CDbl(InputBox("Weight (kg):", "PaverBD", "12.5"))

    ' 6. Build JSON payload
    Dim jsonPayload As String
    jsonPayload = BuildJsonPayload(dieCode, componentName, materialGrade, _
                                    hardnessHRC, bboxX, bboxY, bboxZ, weightKg)

    ' 7. POST to PaverBD API
    Dim response As String
    Dim httpStatus As Long

    If PostToPaverBD(jsonPayload, response, httpStatus) Then
        If httpStatus = 200 Then
            MsgBox "Component exported to PaverBD successfully!" & vbCrLf & vbCrLf & _
                   "Response: " & Left(response, 500), vbInformation, "PaverBD"
        Else
            MsgBox "PaverBD API returned status " & httpStatus & ":" & vbCrLf & _
                   Left(response, 500), vbWarning, "PaverBD"
        End If
    Else
        MsgBox "Failed to connect to PaverBD API at:" & vbCrLf & _
               PAVERBD_API_URL & vbCrLf & vbCrLf & _
               "Ensure the backend is running on port 8010.", vbCritical, "PaverBD"
    End If

    Exit Sub

ErrorHandler:
    MsgBox "Error in PaverBD export: " & Err.Description & _
           " (Error " & Err.Number & ")", vbCritical, "PaverBD Error"
End Sub


'==============================================================================
' Extract die code from the VISI file name
' Convention: filename contains the die number, e.g., "TR-2401-001_assembly.wkf"
'==============================================================================
Private Function ExtractDieCode() As String
    On Error Resume Next

    ' --- ADAPT: Get filename from VISI ---
    ' Dim filePath As String
    ' filePath = visiApp.ActiveDocument.FullName
    ' Dim fileName As String
    ' fileName = Mid(filePath, InStrRev(filePath, "\") + 1)
    '
    ' ' Extract die code pattern: TR-YYMM-NNN or similar
    ' Dim regex As Object
    ' Set regex = CreateObject("VBScript.RegExp")
    ' regex.Pattern = "(TR-\d{4}-\d{3})"
    ' regex.IgnoreCase = True
    ' If regex.Test(fileName) Then
    '     ExtractDieCode = regex.Execute(fileName)(0).Value
    ' End If

    ExtractDieCode = ""  ' Return empty to trigger manual input
End Function


'==============================================================================
' Build JSON payload for the API
'==============================================================================
Private Function BuildJsonPayload(dieCode As String, componentName As String, _
    materialGrade As String, hardnessHRC As Variant, _
    bboxX As Double, bboxY As Double, bboxZ As Double, _
    weightKg As Double) As String

    Dim json As String
    json = "{"
    json = json & """die_code"": """ & EscapeJson(dieCode) & ""","
    json = json & """component_name"": """ & EscapeJson(componentName) & ""","
    json = json & """material"": """ & EscapeJson(materialGrade) & ""","

    If IsNull(hardnessHRC) Then
        json = json & """hardness_hrc"": null,"
    Else
        json = json & """hardness_hrc"": " & CStr(hardnessHRC) & ","
    End If

    json = json & """bbox_x_mm"": " & FormatNumber(bboxX, 2, vbTrue, vbFalse, vbFalse) & ","
    json = json & """bbox_y_mm"": " & FormatNumber(bboxY, 2, vbTrue, vbFalse, vbFalse) & ","
    json = json & """bbox_z_mm"": " & FormatNumber(bboxZ, 2, vbTrue, vbFalse, vbFalse) & ","
    json = json & """weight_kg"": " & FormatNumber(weightKg, 3, vbTrue, vbFalse, vbFalse)
    json = json & "}"

    BuildJsonPayload = json
End Function


'==============================================================================
' Escape special characters in JSON strings
'==============================================================================
Private Function EscapeJson(s As String) As String
    Dim result As String
    result = Replace(s, "\", "\\")
    result = Replace(result, """", "\""")
    result = Replace(result, vbCr, "\r")
    result = Replace(result, vbLf, "\n")
    result = Replace(result, vbTab, "\t")
    EscapeJson = result
End Function


'==============================================================================
' POST JSON to the PaverBD API using WinHTTP
'==============================================================================
Private Function PostToPaverBD(jsonPayload As String, ByRef response As String, _
    ByRef httpStatus As Long) As Boolean

    On Error GoTo HttpError

    Dim http As Object
    Set http = CreateObject("WinHttp.WinHttpRequest.5.1")

    http.Open "POST", PAVERBD_API_URL, False
    http.SetRequestHeader "Content-Type", "application/json"
    http.SetRequestHeader "Accept", "application/json"

    ' If JWT auth is needed, add the token here:
    ' http.SetRequestHeader "Authorization", "Bearer " & GetStoredToken()

    ' For cookie-based auth (httpOnly), the WinHTTP cookie jar handles this
    ' if a previous login was done in the same session.

    http.SetTimeouts API_TIMEOUT_MS, API_TIMEOUT_MS, API_TIMEOUT_MS, API_TIMEOUT_MS
    http.Send jsonPayload

    httpStatus = http.Status
    response = http.ResponseText

    PostToPaverBD = True
    Exit Function

HttpError:
    response = Err.Description
    httpStatus = 0
    PostToPaverBD = False
End Function


'==============================================================================
' Optional: Batch export all components in the assembly
' Iterates through all bodies/components in the active VISI assembly
' and sends each one to PaverBD.
'==============================================================================
Public Sub PaverBD_ExportAllComponents()
    ' --- ADAPT THIS ENTIRE SUB TO YOUR VISI VERSION ---
    '
    ' Dim visiApp As Object
    ' Set visiApp = GetObject(, "VISI.Application")
    ' Dim assembly As Object
    ' Set assembly = visiApp.ActiveDocument.Assembly  ' or .Bodies
    '
    ' Dim dieCode As String
    ' dieCode = InputBox("Enter die code:", "PaverBD Batch Export")
    ' If dieCode = "" Then Exit Sub
    '
    ' Dim i As Long
    ' Dim exported As Long: exported = 0
    ' Dim failed As Long: failed = 0
    '
    ' For i = 1 To assembly.Count
    '     Dim body As Object
    '     Set body = assembly.Item(i)
    '
    '     ' Get bounding box
    '     Dim xMin As Double, yMin As Double, zMin As Double
    '     Dim xMax As Double, yMax As Double, zMax As Double
    '     body.GetBoundingBox xMin, yMin, zMin, xMax, yMax, zMax
    '
    '     Dim json As String
    '     json = BuildJsonPayload(dieCode, body.Name, _
    '         body.Material.Grade, body.Material.Hardness, _
    '         Abs(xMax - xMin), Abs(yMax - yMin), Abs(zMax - zMin), _
    '         body.MassProperties.Mass / 1000)
    '
    '     Dim resp As String, stat As Long
    '     If PostToPaverBD(json, resp, stat) And stat = 200 Then
    '         exported = exported + 1
    '     Else
    '         failed = failed + 1
    '     End If
    ' Next i
    '
    ' MsgBox "Batch export complete:" & vbCrLf & _
    '        "Exported: " & exported & vbCrLf & _
    '        "Failed: " & failed, vbInformation, "PaverBD"

    MsgBox "Batch export not yet configured for this VISI version." & vbCrLf & _
           "Adapt the PaverBD_ExportAllComponents sub in the macro source.", _
           vbInformation, "PaverBD"
End Sub
