@echo off
rem Builds Furuta_Final_Technical_Report.docx and .pdf. Needs Python (python-docx, Pillow) and Microsoft Word. Close both files first.
cd /d "%~dp0"
python build_final_report.py "%~dp0_raw.docx" || exit /b 1
powershell -NoProfile -ExecutionPolicy Bypass -File word_finalize.ps1 "%~dp0_raw.docx" "%~dp0Furuta_Final_Technical_Report.docx" "%~dp0Furuta_Final_Technical_Report.pdf"
del "%~dp0_raw.docx"
