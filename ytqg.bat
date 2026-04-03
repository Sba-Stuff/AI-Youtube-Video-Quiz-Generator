@echo off
title AI Quiz Generator - YouTube Video Quiz
color 0A

if not exist "ytqg.ps1" (
    echo [ERROR] ytqg.ps1 not found!
    pause
    exit /b 1
)

:menu
cls
echo ============================================================
echo        AI Quiz Generator - Create MCQs from YouTube
echo ============================================================
echo.
echo This tool creates competitive multiple-choice quizzes
echo from any YouTube video using AI.
echo.
echo ============================================================
echo.

set /p videoUrl="YouTube URL: "

if "%videoUrl%"=="" (
    echo [ERROR] No URL entered!
    timeout /t 2 >nul
    goto menu
)

cls
echo ============================================================
echo        Quiz Configuration
echo ============================================================
echo.
set /p numQuestions="Number of questions [default: 10]: "
if "%numQuestions%"=="" set numQuestions=10

set /p optionsPerQ="Options per question [default: 4]: "
if "%optionsPerQ%"=="" set optionsPerQ=4

echo.
echo Difficulty Level:
echo   [1] Easy - Basic recall
echo   [2] Medium - Understanding and application
echo   [3] Hard - Analysis and critical thinking
echo.
set /p difficultyChoice="Select difficulty (1-3) [default: 2]: "

if "%difficultyChoice%"=="1" set difficulty=Easy
if "%difficultyChoice%"=="2" set difficulty=Medium
if "%difficultyChoice%"=="3" set difficulty=Hard
if "%difficulty%"=="" set difficulty=Medium

echo.
echo Output Format:
echo   [1] Text only
echo   [2] HTML only (interactive)
echo   [3] JSON only
echo   [4] All formats
echo.
set /p formatChoice="Select format (1-4) [default: 4]: "

if "%formatChoice%"=="1" set format=Text
if "%formatChoice%"=="2" set format=HTML
if "%formatChoice%"=="3" set format=JSON
if "%formatChoice%"=="4" set format=All
if "%format%"=="" set format=All

cls
echo ============================================================
echo        Generating Quiz
echo ============================================================
echo.
echo URL: %videoUrl%
echo Questions: %numQuestions%
echo Options per question: %optionsPerQ%
echo Difficulty: %difficulty%
echo Format: %format%
echo.
echo This may take 1-2 minutes...
echo.
echo ============================================================
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "ytqg.ps1" -VideoUrl "%videoUrl%" -NumQuestions %numQuestions% -OptionsPerQuestion %optionsPerQ% -Difficulty %difficulty% -OutputFormat %format%

echo.
echo ============================================================
echo.
echo Quiz files created in current directory!
echo.
pause