# 📚 AI YouTube Quiz Generator

**Transform any YouTube video into a challenging multiple-choice quiz using local AI.**

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1+-blue.svg)](https://github.com/PowerShell/PowerShell)
[![LM Studio](https://img.shields.io/badge/LM%20Studio-Ready-purple.svg)](https://lmstudio.ai/)

---

## 📖 Description

This tool automatically generates **competitive multiple-choice quizzes** from any YouTube video by analyzing its subtitles with a local LLM. Perfect for educators, students, content creators, and self-learners who want to test comprehension and reinforce learning.

### How It Works
YouTube URL → Download Subtitles → AI Analysis → Generate Quiz → Multiple Formats
↓
Text / HTML / JSON


### Key Features

- **Competitive Question Design** - Options are carefully crafted to be plausible and challenging
- **Three Difficulty Levels** - Easy (recall), Medium (application), Hard (analysis)
- **Multiple Output Formats** - Text, Interactive HTML, JSON, or all three
- **Customizable Quiz Size** - Choose number of questions and options per question
- **Local & Private** - No data sent to the cloud, runs entirely on your machine
- **Automatic Answer Key** - Includes explanations for each correct answer

---

## 🎯 Why Use This?

| Use Case | Benefit |
|----------|---------|
| **Teachers** | Create comprehension checks from educational videos instantly |
| **Students** | Test understanding after watching tutorials or lectures |
| **Content Creators** | Generate engagement quizzes for your audience |
| **Self-Learners** | Reinforce learning from online courses |
| **Trainers** | Create assessment tools from training videos |

---

## ✨ Features Breakdown

### Difficulty Levels

| Level | Complexity | Distractor Quality | Question Style |
|-------|------------|-------------------|----------------|
| **Easy** | Basic recall | Clearly different | Straightforward |
| **Medium** | Moderate understanding | Somewhat similar | Thought-provoking |
| **Hard** | Deep analysis | Very similar | Complex wording |

### Output Formats

| Format | Description | Best For |
|--------|-------------|----------|
| **Text** | Printable quiz with answer key | Paper tests, offline use |
| **HTML** | Interactive web quiz with scoring | Online testing, self-assessment |
| **JSON** | Machine-readable format | API integration, custom apps |
| **All** | Generates all three formats | Maximum flexibility |

### Interactive HTML Features

- Clickable options with visual feedback
- Show/hide answers toggle
- Automatic score calculation
- Mobile-responsive design
- Explanations for each answer

---

## 🛠️ Prerequisites

### Required Software

| Tool | Purpose | Download |
|------|---------|----------|
| **PowerShell 5.1+** | Script runtime | Built into Windows |
| **LM Studio** | Local LLM server | [lmstudio.ai](https://lmstudio.ai/) |
| **yt-dlp** | YouTube subtitle download | [github.com/yt-dlp/yt-dlp](https://github.com/yt-dlp/yt-dlp) |

### LM Studio Setup

1. Download and install [LM Studio](https://lmstudio.ai/)
2. Download a model (recommended: Qwen2.5-3B, LFM2-3B, or Gemma 3-4B)
3. Load the model in the chat pane
4. **Start the Local Inference Server**:
   - Click Settings (gear icon)
   - Find "Local Inference Server"
   - Toggle switch **ON**
   - Ensure port is `1234`

### File Structure

Place all files in the same directory:
yt-dlp.exe
ytqg.ps1
ytqg.bat

