
"""
InsightX - Predictive Analytics Platform Backend
FastAPI Application
"""

import os
import glob
from pathlib import Path
import uuid
import pandas as pd
from datetime import datetime
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from app.api.v1.endpoints import auth, dataset, ocr, cleaning, analytics, prediction, insights, reports, query, comprehensive, process, analysis
from app.core.config import settings

app = FastAPI(
    title="InsightX API",
    description="Predictive Analytics Platform API - Real Data Analysis",
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc",
)

# Configure CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.on_event("startup")
async def startup_event():
    """Skip loading datasets on startup for better performance"""
    print("=== Backend started - datasets will be loaded on demand ===\n")

# Include API routers
app.include_router(auth.router, prefix="/api/v1/auth", tags=["Authentication"])
app.include_router(dataset.router, prefix="/api/v1/datasets", tags=["Datasets"])
app.include_router(ocr.router, prefix="/api/v1/ocr", tags=["OCR"])
app.include_router(cleaning.router, prefix="/api/v1/cleaning", tags=["Data Cleaning"])
app.include_router(analytics.router, prefix="/api/v1/analytics", tags=["Analytics"])
app.include_router(prediction.router, prefix="/api/v1/prediction", tags=["Predictions"])
app.include_router(insights.router, prefix="/api/v1/insights", tags=["Insights"])
app.include_router(reports.router, prefix="/api/v1/reports", tags=["Reports"])
app.include_router(query.router, prefix="/api/v1/query", tags=["Natural Language Query"])
app.include_router(comprehensive.router, prefix="/api/v1/comprehensive", tags=["Comprehensive Analysis"])
app.include_router(process.router, prefix="/api/v1/process", tags=["Data Processing"])
app.include_router(analysis.router, prefix="/api/v1/analysis", tags=["Data Analysis"])


@app.get("/")
async def root():
    """Root endpoint"""
    return {
        "name": "InsightX API",
        "version": "1.0.0",
        "description": "Predictive Analytics Platform API - Real Data Analysis",
        "docs": "/docs",
        "features": [
            "Real data upload and processing (CSV, Excel)",
            "Statistical analysis and descriptive statistics",
            "AI-powered insights generation",
            "Machine learning model training",
            "Time series forecasting",
            "Natural language queries",
            "Data cleaning and preprocessing"
        ]
    }


@app.get("/health")
async def health_check():
    """Health check endpoint"""
    return {"status": "backend running"}


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
