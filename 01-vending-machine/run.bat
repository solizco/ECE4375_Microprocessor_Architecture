@echo off
rem run.bat - Nicholas Soliz - ECE4375/5375 Project 1
rem Compile and run the testbench with Icarus Verilog (Windows).
cd /d "%~dp0"
iverilog -o project1.vvp main_tb.v
if errorlevel 1 exit /b 1
vvp project1.vvp
