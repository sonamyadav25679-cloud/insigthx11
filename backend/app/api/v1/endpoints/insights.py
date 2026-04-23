"""
AI Insights Endpoints - Real AI-Powered Analysis
"""

from fastapi import APIRouter, HTTPException
from app.core.data_processor import get_dataset, generate_insights, analyze_data_quality

router = APIRouter()

# Cache for insights (in production, use a database)
INSIGHTS_CACHE: dict = {}


@router.get("/{dataset_id}")
async def get_insights(dataset_id: str):
    """
    Get AI-powered insights for a dataset
    """
    df = get_dataset(dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    # Check cache
    if dataset_id in INSIGHTS_CACHE:
        return INSIGHTS_CACHE[dataset_id]
    
    try:
        # Generate insights
        insights = generate_insights(df)
        
        # Also get quality-based insights
        quality = analyze_data_quality(df)
        
        result = {
            "dataset_id": dataset_id,
            "insights": insights,
            "total_insights": len(insights),
            "by_type": {
                "trends": len([i for i in insights if i.get('type') == 'trend']),
                "correlations": len([i for i in insights if i.get('type') == 'correlation']),
                "warnings": len([i for i in insights if i.get('type') == 'warning']),
                "predictions": len([i for i in insights if i.get('type') == 'prediction']),
                "patterns": len([i for i in insights if i.get('type') == 'pattern']),
            },
            "by_impact": {
                "high": len([i for i in insights if i.get('impact') == 'high']),
                "medium": len([i for i in insights if i.get('impact') == 'medium']),
                "low": len([i for i in insights if i.get('impact') == 'low']),
            },
            "data_quality": {
                "score": quality.get('quality_score', 0),
                "issues_count": len(quality.get('recommendations', []))
            }
        }
        
        # Cache the result
        INSIGHTS_CACHE[dataset_id] = result
        
        return result
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error generating insights: {str(e)}")


@router.get("/{dataset_id}/summary")
async def get_insights_summary(dataset_id: str):
    """
    Get a summary of all insights
    """
    df = get_dataset(dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    # Check cache or generate
    if dataset_id not in INSIGHTS_CACHE:
        insights = generate_insights(df)
        INSIGHTS_CACHE[dataset_id] = {"insights": insights}
    else:
        insights = INSIGHTS_CACHE[dataset_id].get("insights", [])
    
    return {
        "dataset_id": dataset_id,
        "total_insights": len(insights),
        "by_type": {
            "trends": len([i for i in insights if i.get('type') == 'trend']),
            "correlations": len([i for i in insights if i.get('type') == 'correlation']),
            "warnings": len([i for i in insights if i.get('type') == 'warning']),
            "predictions": len([i for i in insights if i.get('type') == 'prediction']),
            "patterns": len([i for i in insights if i.get('type') == 'pattern']),
        },
        "by_impact": {
            "high": len([i for i in insights if i.get('impact') == 'high']),
            "medium": len([i for i in insights if i.get('impact') == 'medium']),
            "low": len([i for i in insights if i.get('impact') == 'low']),
        }
    }


@router.post("/{dataset_id}/refresh")
async def refresh_insights(dataset_id: str):
    """
    Refresh insights (clear cache and regenerate)
    """
    df = get_dataset(dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    # Clear cache
    if dataset_id in INSIGHTS_CACHE:
        del INSIGHTS_CACHE[dataset_id]
    
    # Generate fresh insights
    insights = generate_insights(df)
    
    return {
        "dataset_id": dataset_id,
        "insights": insights,
        "total_insights": len(insights),
        "message": "Insights refreshed successfully"
    }


@router.get("/{dataset_id}/insight/{insight_id}")
async def get_insight_detail(dataset_id: str, insight_id: str):
    """
    Get detailed information about a specific insight
    """
    df = get_dataset(dataset_id)
    if df is None:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    # Get from cache or generate
    if dataset_id in INSIGHTS_CACHE:
        insights = INSIGHTS_CACHE[dataset_id].get("insights", [])
    else:
        insights = generate_insights(df)
    
    # Find the specific insight
    insight = next((i for i in insights if i.get('id') == insight_id), None)
    
    if insight is None:
        raise HTTPException(status_code=404, detail="Insight not found")
    
    return insight
