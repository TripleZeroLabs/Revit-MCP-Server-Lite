@echo off
rem Installs Revit MCP Lite for the current user. Double-click, or run with options:
rem   install.cmd -Years 2025,2026      install for these Revit versions only
rem   install.cmd -NoClaudeDesktop      don't touch Claude Desktop's configuration
rem   install.cmd -Uninstall            remove everything
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" -Pause %*
exit /b %errorlevel%
