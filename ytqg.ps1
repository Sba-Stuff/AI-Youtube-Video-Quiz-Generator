<#
.SYNOPSIS
Generates multiple-choice quiz questions from YouTube video transcripts using local LLM.
.DESCRIPTION
1. Downloads subtitles from a YouTube video
2. Sends transcript to local LLM (LM Studio)
3. Generates MCQs with competitive distractors (similar-looking options)
4. Creates quiz in multiple formats (text, HTML, JSON)
.PARAMETER VideoUrl
YouTube URL to generate quiz from
.PARAMETER NumQuestions
Number of questions to generate (default: 10)
.PARAMETER OptionsPerQuestion
Number of options per question (default: 4)
.PARAMETER Difficulty
Quiz difficulty: Easy, Medium, Hard (default: Medium)
.PARAMETER OutputFormat
Output format: Text, HTML, JSON, All (default: All)
.PARAMETER Language
Subtitle language (default: en)
.EXAMPLE
.\Generate-YoutubeQuiz.ps1 -VideoUrl "https://youtu.be/VIDEO_ID" -NumQuestions 15 -OptionsPerQuestion 4 -Difficulty Hard
#>

param(
    [Parameter(Mandatory=$true)]
    [string]$VideoUrl,
    [int]$NumQuestions = 10,
    [int]$OptionsPerQuestion = 4,
    [ValidateSet("Easy", "Medium", "Hard")]
    [string]$Difficulty = "Medium",
    [ValidateSet("Text", "HTML", "JSON", "All")]
    [string]$OutputFormat = "All",
    [string]$Language = "en",
    [switch]$KeepSubtitles
)

#region Helper functions
function Write-Info($msg) { Write-Host "[INFO] $msg" -ForegroundColor Cyan }
function Write-ErrorMsg($msg) { Write-Host "[ERROR] $msg" -ForegroundColor Red }
function Write-Success($msg) { Write-Host "[SUCCESS] $msg" -ForegroundColor Green }
function Write-LLM($msg) { Write-Host "[LLM] $msg" -ForegroundColor Magenta }
function Write-Step($msg) { Write-Host "[STEP] $msg" -ForegroundColor Yellow }
#endregion

#region Check dependencies
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
Write-Step "Checking dependencies..."

# Check for yt-dlp
$ytdlp = $null
if (Test-Path (Join-Path $scriptDir "yt-dlp.exe")) {
    $ytdlp = Join-Path $scriptDir "yt-dlp.exe"
    Write-Info "Found yt-dlp.exe"
}
elseif (Get-Command "yt-dlp" -ErrorAction SilentlyContinue) {
    $ytdlp = "yt-dlp"
    Write-Info "Found yt-dlp in PATH"
}
else {
    Write-ErrorMsg "yt-dlp.exe not found"
    exit 1
}

# Test LM Studio connection
$lmStudioUrl = "http://localhost:1234/v1/chat/completions"
Write-Step "Checking LM Studio connection..."

try {
    $testBody = '{"model":"local-model","messages":[{"role":"user","content":"test"}],"max_tokens":5}'
    $testResponse = Invoke-RestMethod -Uri $lmStudioUrl -Method Post -Headers @{"Content-Type"="application/json"} -Body $testBody -TimeoutSec 10 -ErrorAction Stop
    Write-Success "LM Studio is responding on port 1234"
}
catch {
    Write-ErrorMsg "LM Studio not responding!"
    exit 1
}
#endregion

#region Create temp directory
$tempDir = Join-Path $env:TEMP "youtube_quiz_$(Get-Random)"
New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
Write-Info "Working directory: $tempDir"
#endregion

#region Get video metadata
Write-Step "Fetching video information..."
try {
    $videoInfoJson = & $ytdlp --dump-json --skip-download --no-warnings $VideoUrl 2>$null | ConvertFrom-Json
    $videoTitle = $videoInfoJson.title
    $videoUploader = $videoInfoJson.uploader
    $videoDuration = $videoInfoJson.duration
    
    Write-Success "Title: $videoTitle"
    Write-Info "Channel: $videoUploader"
    Write-Info "Duration: $([math]::Round($videoDuration/60,1)) minutes"
    
    $safeTitle = $videoTitle -replace '[^\w\s-]', '' -replace '\s+', '_' -replace '^.{0,50}', '$0'
}
catch {
    Write-ErrorMsg "Failed to fetch video metadata: $_"
    exit 1
}
#endregion

#region Download and parse subtitles
Write-Step "Downloading subtitles in language: $Language"

& $ytdlp --write-subs --sub-lang $Language --sub-format srt --skip-download -o "$tempDir\sub" --no-playlist --no-warnings $VideoUrl 2>&1 | Out-Null

$srtFile = Get-ChildItem $tempDir -Filter "*.srt" | Select-Object -First 1

if (-not $srtFile) {
    Write-Info "No manual subtitles, trying auto-generated..."
    & $ytdlp --write-auto-subs --sub-lang $Language --sub-format srt --skip-download -o "$tempDir\sub" --no-playlist --no-warnings $VideoUrl 2>&1 | Out-Null
    $srtFile = Get-ChildItem $tempDir -Filter "*.srt" | Select-Object -First 1
}

if (-not $srtFile) {
    Write-ErrorMsg "No subtitles available"
    exit 1
}

Write-Success "Subtitles downloaded"

# Parse subtitles
function Parse-SRT {
    param([string]$path)
    $content = Get-Content $path -Raw -ErrorAction SilentlyContinue
    if (-not $content) { return @() }
    
    $blocks = $content -split "`r`n`r`n"
    $result = @()
    
    foreach ($block in $blocks) {
        if ($block -match '\d+\r?\n\d{2}:\d{2}:\d{2},\d{3} --> \d{2}:\d{2}:\d{2},\d{3}\r?\n(.*)') {
            $text = $matches[1] -replace "`r`n", " "
            if ($text.Trim()) {
                $result += $text.Trim()
            }
        }
    }
    return $result
}

$subtitleTexts = Parse-SRT -path $srtFile.FullName
$fullTranscript = $subtitleTexts -join " "
Write-Info "Transcript length: $($fullTranscript.Length) characters"

# Limit transcript size
if ($fullTranscript.Length -gt 10000) {
    $fullTranscript = $fullTranscript.Substring(0, 10000)
    Write-Info "Truncated to 10000 characters"
}
#endregion

#region Generate quiz with LLM
Write-Step "Generating $NumQuestions quiz questions (Difficulty: $Difficulty)..."

# Configure difficulty settings
$difficultySettings = @{
    Easy = @{
        complexity = "basic recall and simple comprehension"
        distractorSimilarity = "clearly different from correct answer"
        questionStyle = "straightforward and direct"
    }
    Medium = @{
        complexity = "moderate understanding and application"
        distractorSimilarity = "somewhat similar to correct answer, requiring careful reading"
        questionStyle = "thought-provoking with some nuance"
    }
    Hard = @{
        complexity = "deep analysis, inference, and critical thinking"
        distractorSimilarity = "very similar to correct answer, testing subtle distinctions"
        questionStyle = "challenging with complex wording and multiple concepts"
    }
}

$settings = $difficultySettings[$Difficulty]

$prompt = @"
You are an expert quiz creator. Create a challenging multiple-choice quiz based on the following video transcript.

Video Title: $videoTitle
Number of Questions: $NumQuestions
Options per Question: $OptionsPerQuestion
Difficulty Level: $Difficulty

Difficulty Requirements:
- Complexity: $($settings.complexity)
- Distractor Quality: $($settings.distractorSimilarity)
- Question Style: $($settings.questionStyle)

IMPORTANT RULES FOR COMPETITIVE QUIZ:
1. All options should be plausible and similar in length/format
2. Distractors (wrong answers) must come from the transcript context
3. Avoid obvious "trick" answers or "all of the above"
4. Options should be grammatically parallel
5. Correct answer should not be consistently longer or shorter
6. Mix question types: factual, conceptual, and application-based

Transcript:
$fullTranscript

Output ONLY valid JSON in this exact format (no other text, no markdown):

{
  "quiz_title": "Quiz Title Based on Video",
  "questions": [
    {
      "question": "Question text here?",
      "options": ["Option A", "Option B", "Option C", "Option D"],
      "correct_answer": 0,
      "explanation": "Brief explanation why this is correct (1 sentence)"
    }
  ]
}

Requirements:
- `correct_answer` is the index (0-based) of the correct option
- Each explanation should reference the transcript
- Ensure options are $OptionsPerQuestion in number
- Make options competitive - wrong answers should be tempting
"@

$body = @{
    model = "local-model"
    messages = @(
        @{ role = "system"; content = "You are an expert quiz creator specializing in creating challenging, competitive multiple-choice questions with plausible distractors." }
        @{ role = "user"; content = $prompt }
    )
    temperature = 0.7
    max_tokens = 4000
} | ConvertTo-Json -Depth 3

try {
    Write-Info "Sending request to LM Studio (may take 1-2 minutes)..."
    $response = Invoke-RestMethod -Uri $lmStudioUrl -Method Post -Headers @{"Content-Type"="application/json"} -Body $body -TimeoutSec 1800 -ErrorAction Stop
    
    $quizJson = $response.choices[0].message.content
    
    # Clean up JSON
    $quizJson = $quizJson -replace '```json\s*', '' -replace '```', ''
    $quizData = $quizJson | ConvertFrom-Json
    
    Write-Success "Quiz generated successfully with $($quizData.questions.Count) questions"
}
catch {
    Write-ErrorMsg "LLM quiz generation failed: $($_.Exception.Message)"
    exit 1
}
#endregion

#region Validate quiz structure
if ($quizData.questions.Count -ne $NumQuestions) {
    Write-Info "LLM generated $($quizData.questions.Count) questions instead of $NumQuestions"
}

foreach ($q in $quizData.questions) {
    if ($q.options.Count -ne $OptionsPerQuestion) {
        Write-Info "Adjusting options count for one question"
        while ($q.options.Count -lt $OptionsPerQuestion) {
            $q.options += "Not specified"
        }
        $q.options = $q.options | Select-Object -First $OptionsPerQuestion
    }
}
#endregion

#region Generate output files
Write-Step "Creating quiz files..."

$timestamp = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
$baseName = "${safeTitle}_quiz_${timestamp}"

# Text format
if ($OutputFormat -in @("Text", "All")) {
    $textFile = "${baseName}.txt"
    $textContent = @"
================================================================================
QUIZ: $($quizData.quiz_title)
================================================================================
Source: $videoTitle
Channel: $videoUploader
URL: $VideoUrl
Questions: $($quizData.questions.Count) | Options each: $OptionsPerQuestion | Difficulty: $Difficulty
Generated: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")
================================================================================

"@

    for ($i = 0; $i -lt $quizData.questions.Count; $i++) {
        $q = $quizData.questions[$i]
        $letterOptions = @("A", "B", "C", "D", "E", "F")
        
        $textContent += @"

QUESTION $($i+1): $($q.question)

"@
        for ($opt = 0; $opt -lt $q.options.Count; $opt++) {
            $textContent += "   $($letterOptions[$opt]) $($q.options[$opt])`n"
        }
        
        $textContent += "`n"
        $textContent += "-" * 60
        $textContent += "`nANSWER $($i+1): $($letterOptions[$q.correct_answer])`n"
        $textContent += "EXPLANATION: $($q.explanation)`n"
        $textContent += "=" * 60
        $textContent += "`n"
    }

    $textContent | Out-File -FilePath $textFile -Encoding UTF8
    Write-Success "Text quiz saved: $textFile"
}

# HTML format
if ($OutputFormat -in @("HTML", "All")) {
    $htmlFile = "${baseName}.html"
    $htmlContent = @"
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Quiz: $($quizData.quiz_title)</title>
    <style>
        * { margin: 0; padding: 0; box-sizing: border-box; }
        body {
            font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            padding: 20px;
            color: #333;
        }
        .container {
            max-width: 900px;
            margin: 0 auto;
            background: white;
            border-radius: 15px;
            padding: 30px;
            box-shadow: 0 20px 60px rgba(0,0,0,0.3);
        }
        h1 {
            color: #667eea;
            margin-bottom: 10px;
        }
        .meta {
            background: #f0f0f0;
            padding: 15px;
            border-radius: 10px;
            margin: 20px 0;
            font-size: 14px;
        }
        .question-card {
            background: #fafafa;
            border-left: 4px solid #667eea;
            padding: 20px;
            margin: 20px 0;
            border-radius: 8px;
            transition: all 0.3s;
        }
        .question-card:hover {
            background: #f5f5f5;
            transform: translateX(5px);
        }
        .question-text {
            font-size: 18px;
            font-weight: 600;
            margin-bottom: 15px;
            color: #333;
        }
        .option {
            display: block;
            padding: 10px;
            margin: 8px 0;
            background: white;
            border: 1px solid #ddd;
            border-radius: 8px;
            cursor: pointer;
            transition: all 0.2s;
        }
        .option:hover {
            background: #e8e8ff;
            border-color: #667eea;
        }
        .option.correct {
            background: #d4edda;
            border-color: #28a745;
        }
        .option.incorrect {
            background: #f8d7da;
            border-color: #dc3545;
        }
        .answer-section {
            margin-top: 15px;
            padding-top: 15px;
            border-top: 1px dashed #ddd;
            display: none;
        }
        .answer-section.show {
            display: block;
        }
        .explanation {
            background: #e7f3ff;
            padding: 12px;
            border-radius: 8px;
            margin-top: 10px;
            font-size: 14px;
        }
        button {
            background: #667eea;
            color: white;
            border: none;
            padding: 12px 24px;
            border-radius: 8px;
            cursor: pointer;
            font-size: 16px;
            margin: 10px 5px;
            transition: all 0.3s;
        }
        button:hover {
            background: #5a67d8;
            transform: translateY(-2px);
        }
        .score {
            text-align: center;
            font-size: 24px;
            font-weight: bold;
            margin: 20px 0;
            padding: 20px;
            background: linear-gradient(135deg, #667eea, #764ba2);
            color: white;
            border-radius: 10px;
        }
        .hidden { display: none; }
        @media (max-width: 600px) {
            .container { padding: 15px; }
            .question-text { font-size: 16px; }
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>Quiz: $($quizData.quiz_title)</h1>
        <div class="meta">
            <strong>Source:</strong> $videoTitle<br>
            <strong>Channel:</strong> $videoUploader<br>
            <strong>Questions:</strong> $($quizData.questions.Count) | 
            <strong>Difficulty:</strong> $Difficulty |
            <strong>Time:</strong> $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")
        </div>
        
        <div style="text-align: center; margin: 20px 0;">
            <button onclick="showAnswers()">Show All Answers</button>
            <button onclick="hideAnswers()">Hide All Answers</button>
            <button onclick="calculateScore()">Calculate Score</button>
        </div>
        
        <div id="questions-container">
"@

    for ($i = 0; $i -lt $quizData.questions.Count; $i++) {
        $q = $quizData.questions[$i]
        $letterOptions = @("A", "B", "C", "D", "E", "F")
        
        $htmlContent += @"
            <div class="question-card" data-qid="$i" data-correct="$($q.correct_answer)">
                <div class="question-text">$($i+1). $($q.question)</div>
"@
        for ($opt = 0; $opt -lt $q.options.Count; $opt++) {
            $htmlContent += @"
                <div class="option" data-opt="$opt" onclick="selectOption(this)">
                    <strong>$($letterOptions[$opt]).</strong> $($q.options[$opt])
                </div>
"@
        }
        $htmlContent += @"
                <div class="answer-section" id="answer-$i">
                    <div class="explanation">
                        <strong>Correct Answer:</strong> $($letterOptions[$q.correct_answer])<br>
                        <strong>Explanation:</strong> $($q.explanation)
                    </div>
                </div>
            </div>
"@
    }

    $htmlContent += @"
        </div>
    </div>
    
    <script>
        var selectedAnswers = new Array($($quizData.questions.Count)).fill(null);
        
        function selectOption(element) {
            var questionCard = element.closest('.question-card');
            var qid = parseInt(questionCard.dataset.qid);
            var selectedOpt = parseInt(element.dataset.opt);
            
            var allOptions = questionCard.querySelectorAll('.option');
            for (var i = 0; i < allOptions.length; i++) {
                allOptions[i].classList.remove('correct', 'incorrect');
                allOptions[i].style.background = '';
            }
            
            if (selectedOpt === parseInt(questionCard.dataset.correct)) {
                element.classList.add('correct');
            } else {
                element.classList.add('incorrect');
            }
            
            selectedAnswers[qid] = selectedOpt;
        }
        
        function showAnswers() {
            for (var i = 0; i < $($quizData.questions.Count); i++) {
                var answerDiv = document.getElementById('answer-' + i);
                answerDiv.classList.add('show');
            }
        }
        
        function hideAnswers() {
            for (var i = 0; i < $($quizData.questions.Count); i++) {
                var answerDiv = document.getElementById('answer-' + i);
                answerDiv.classList.remove('show');
            }
        }
        
        function calculateScore() {
            var score = 0;
            for (var i = 0; i < $($quizData.questions.Count); i++) {
                var questionCard = document.querySelector('.question-card[data-qid="' + i + '"]');
                var correct = parseInt(questionCard.dataset.correct);
                if (selectedAnswers[i] === correct) {
                    score++;
                }
            }
            
            var percentage = (score / $($quizData.questions.Count) * 100).toFixed(1);
            var message = "You scored " + score + " out of $($quizData.questions.Count) (" + percentage + "%)\n";
            
            if (percentage >= 90) message += "Excellent! Mastery level!";
            else if (percentage >= 70) message += "Good job! You understood well.";
            else if (percentage >= 50) message += "Not bad! Review the material again.";
            else message += "Keep studying! Watch the video again.";
            
            alert(message);
        }
    </script>
</body>
</html>
"@

    $htmlContent | Out-File -FilePath $htmlFile -Encoding UTF8
    Write-Success "HTML quiz saved: $htmlFile"
}

# JSON format
if ($OutputFormat -in @("JSON", "All")) {
    $jsonFile = "${baseName}.json"
    $quizData | ConvertTo-Json -Depth 10 | Out-File -FilePath $jsonFile -Encoding UTF8
    Write-Success "JSON quiz saved: $jsonFile"
}

# Answer key file
$answerFile = "${baseName}_answers.txt"
$answerContent = @"
QUIZ ANSWER KEY: $($quizData.quiz_title)
================================================================================

"@

$letterOptions = @("A", "B", "C", "D", "E", "F")
for ($i = 0; $i -lt $quizData.questions.Count; $i++) {
    $q = $quizData.questions[$i]
    $answerContent += "Q$($i+1): $($letterOptions[$q.correct_answer]) - $($q.explanation)`n"
}

$answerContent | Out-File -FilePath $answerFile -Encoding UTF8
Write-Success "Answer key saved: $answerFile"
#endregion

#region Display summary
Write-Success ""
Write-Success "============================================================"
Write-Success "QUIZ GENERATION COMPLETE!"
Write-Success "============================================================"
Write-Info "Quiz Title: $($quizData.quiz_title)"
Write-Info "Questions: $($quizData.questions.Count)"
Write-Info "Options per question: $OptionsPerQuestion"
Write-Info "Difficulty: $Difficulty"
Write-Info ""
Write-Info "Files created:"
if ($OutputFormat -in @("Text", "All")) { Write-Info "  Text: $textFile" }
if ($OutputFormat -in @("HTML", "All")) { Write-Info "  HTML: $htmlFile" }
if ($OutputFormat -in @("JSON", "All")) { Write-Info "  JSON: $jsonFile" }
Write-Info "  Answer Key: $answerFile"
Write-Success "============================================================"
#endregion

#region Cleanup
if (-not $KeepSubtitles) {
    Remove-Item $tempDir -Recurse -Force -ErrorAction SilentlyContinue
}
#endregion