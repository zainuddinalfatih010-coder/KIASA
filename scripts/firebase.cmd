@echo off
setlocal
set "ROOT=%~dp0.."
set "TEMP=%ROOT%\.local\tmp"
set "TMP=%TEMP%"
set "FIREBASE_EMULATORS_PATH=%ROOT%\.local\firebase-emulators"
set "CI=true"
if not exist "%ROOT%\.local\firebase-cli\node_modules\.bin\firebase.cmd" (
 echo Local Firebase CLI not installed. Run scripts\bootstrap-firebase.ps1.
 exit /b 1
)
call "%ROOT%\.local\firebase-cli\node_modules\.bin\firebase.cmd" %*
exit /b %errorlevel%