@echo off
rem Starts the test build on a PC WITHOUT Windows Hello: its keys are a stand-in, in a plain file. For made-up vaults only.
set VULTI_TEST_KEYS=1
set A=%LOCALAPPDATA%\Programs\Vulti Blood Screens\vulti.exe
if not exist "%A%" ( echo Install the test build first: run the setup file beside this one. & pause & exit /b 1 )
start "" "%A%"
