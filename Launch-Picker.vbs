Option Explicit

Dim shell, files, root, command
Set shell = CreateObject("WScript.Shell")
Set files = CreateObject("Scripting.FileSystemObject")
root = files.GetParentFolderName(WScript.ScriptFullName)
command = """" & root & "\dist\OmarchyThemeSystem.exe"""
shell.Run command, 1, False
