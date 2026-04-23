#!/bin/bash
echo "========================================"
echo "Starting InsightX Backend Server..."
echo "========================================"
echo ""

cd "$(dirname "$0")/backend"

echo "Installing dependencies (if needed)..."
pip install -r requirements.txt -q

echo ""
echo "Starting server on http://localhost:8000"
echo ""
python -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
