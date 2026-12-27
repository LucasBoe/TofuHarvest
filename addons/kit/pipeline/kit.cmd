@echo off
rem The kit's pipeline: addons\kit\pipeline\kit test, or ... kit export windows, kit update. GODOT names the editor's console executable.
if "%GODOT%"=="" set "GODOT=godot"
rem On one line, as an update replaces this file while it runs.
"%GODOT%" --headless --no-header --path "%~dp0runner" --script run.gd -- %* & exit /b
