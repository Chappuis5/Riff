#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p .build/web
swiftc Riff/{RiffData,Notation,Studies,Chords,Curriculum,PianoCourse,AdvancedCourse,StudyPlan,PracticeCore,Portable}.swift Tools/Portable/main.swift -o .build/web/catalog
.build/web/catalog Web/catalog.json
python3 Tools/Portable/package.py
python3 Tools/Portable/check.py
