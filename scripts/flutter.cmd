@echo off
setlocal
set "ROOT=%~dp0.."
if exist "D:\AndroidSDK" set "ANDROID_HOME=D:\AndroidSDK"
if defined ANDROID_HOME set "ANDROID_SDK_ROOT=%ANDROID_HOME%"
set "PUB_CACHE=%ROOT%\.local\pub-cache"
set "GRADLE_USER_HOME=%ROOT%\.local\gradle"
set "TEMP=%ROOT%\.local\tmp"
set "TMP=%TEMP%"
set "CI=true"
set "FLUTTER_SUPPRESS_ANALYTICS=true"
set "DART_SUPPRESS_ANALYTICS=true"
if not exist "%ROOT%\.local\sdk\flutter\bin\flutter.bat" (
  echo Flutter SDK not installed. Run scripts\bootstrap-flutter.ps1 first.
  exit /b 1
)
if not exist "%TEMP%" mkdir "%TEMP%"
call "%ROOT%\.local\sdk\flutter\bin\flutter.bat" %*
exit /b %errorlevel%
