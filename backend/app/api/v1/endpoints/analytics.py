"""
Professional Analytics Engine - MOST IMPORTANT FEATURE
Auto-detects dataset type and generates appropriate charts
- Numeric columns → Histogram
- Categorical columns → Bar Chart
- Date + Numeric → Line Chart (Trend)
"""
import pandas as pd
import numpy as np
import math
import os
import uuid
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from pathlib import Path
from fastapi import APIRouter, HTTPException
from fastapi.responses import FileResponse
from typing import Optional, List, Dict, Any

router = APIRouter()

# Charts directory
CHARTS_DIR = Path("reports/charts")
CHARTS_DIR.mkdir(parents=True, exist_ok=True)

def clean_float(value):
    """Convert numpy floats to Python floats, handling NaN and inf"""
    if isinstance(value, (np.floating, float)):
        if math.isnan(value) or math.isinf(value):
            return None
        return float(value)
    return value

def clean_value(value):
    """Clean a single value, replacing NaN/inf with None"""
    if isinstance(value, (np.floating, float)):
        if math.isnan(value) or math.isinf(value):
            return None
    elif isinstance(value, (np.integer, int)):
        return int(value)
    elif isinstance(value, (np.bool_, bool)):
        return bool(value)
    return value

def clean_dict(data):
    """Recursively clean a dictionary, replacing NaN with None"""
    if isinstance(data, dict):
        return {k: clean_dict(v) for k, v in data.items()}
    elif isinstance(data, list):
        return [clean_dict(item) for item in data]
    else:
        return clean_value(data)


def generate_chart_image(df: pd.DataFrame, dataset_id: str, chart_type: str, column: str = None, x_col: str = None, y_col: str = None) -> Dict[str, str]:
    """Generate a chart image and return the URL and explanation"""
    chart_id = str(uuid.uuid4())[:8]
    chart_path = CHARTS_DIR / f"{dataset_id}_{chart_type}_{chart_id}.png"
    
    # First, try to find existing chart for this dataset and chart type
    existing_charts = list(CHARTS_DIR.glob(f"{dataset_id}_*_{chart_type}.png"))
    if existing_charts:
        # Use existing chart
        existing_name = existing_charts[0].name
        existing_id = existing_name.replace(f"{dataset_id}_{chart_type}_", "").replace(".png", "")
        print(f"[DEBUG] Using existing chart: {existing_name}")
        
        # Generate explanation based on chart type and data
        explanation = _generate_explanation(df, chart_type, column, x_col, y_col)
        
        return {
            "image_url": f"/api/v1/analytics/charts/{dataset_id}_{chart_type}_{existing_id}.png",
            "explanation": explanation,
            "chart_id": f"{dataset_id}_{chart_type}_{existing_id}"
        }
    
    try:
        fig, ax = plt.subplots(figsize=(10, 6))
        
        if chart_type == "bar" and column:
            # Bar chart for categorical data
            value_counts = df[column].value_counts().head(10)
            colors = plt.cm.viridis(np.linspace(0, 1, len(value_counts)))
            bars = ax.bar(range(len(value_counts)), value_counts.values, color=colors)
            ax.set_xticks(range(len(value_counts)))
            ax.set_xticklabels(value_counts.index, rotation=45, ha='right')
            ax.set_xlabel(column, fontsize=12)
            ax.set_ylabel('Count', fontsize=12)
            ax.set_title(f'{column} Distribution', fontsize=14, fontweight='bold')
            ax.grid(axis='y', alpha=0.3)
            
            # Generate explanation
            total = sum(value_counts.values)
            top_pct = (value_counts.values[0] / total * 100) if total > 0 else 0
            explanation = f"This bar chart shows the distribution of categories in '{column}'. The most common value is '{value_counts.index[0]}' with {top_pct:.1f}% of the total ({value_counts.values[0]} occurrences). This helps identify dominant categories in your dataset."
            
        elif chart_type == "histogram" and column:
            # Histogram for numeric data
            data = df[column].dropna()
            n, bins, patches = ax.hist(data, bins=15, color='steelblue', edgecolor='white', alpha=0.8)
            ax.set_xlabel(column, fontsize=12)
            ax.set_ylabel('Frequency', fontsize=12)
            ax.set_title(f'{column} Distribution (Histogram)', fontsize=14, fontweight='bold')
            ax.grid(axis='y', alpha=0.3)
            
            # Generate explanation
            mean_val = data.mean()
            median_val = data.median()
            std_val = data.std()
            explanation = f"This histogram shows the frequency distribution of '{column}'. The data has a mean of {mean_val:.2f} and median of {median_val:.2f}. The standard deviation is {std_val:.2f}, indicating the spread of values around the mean."
            
        elif chart_type == "line" and x_col and y_col:
            # Line chart for trends
            if x_col in df.columns and pd.api.types.is_datetime64_any_dtype(df[x_col]):
                df_sorted = df.sort_values(by=x_col)
                x_values = df_sorted[x_col].dt.strftime('%Y-%m-%d').tolist()[:30]
                y_values = df_sorted[y_col].tolist()[:30]
            else:
                y_values = df[y_col].dropna().tolist()[:30]
                x_values = list(range(1, len(y_values) + 1))
            
            ax.plot(x_values, y_values, marker='o', linewidth=2, markersize=6, color='#10B981')
            ax.fill_between(range(len(y_values)), y_values, alpha=0.3, color='#10B981')
            ax.set_xlabel(x_col or 'Index', fontsize=12)
            ax.set_ylabel(y_col, fontsize=12)
            ax.set_title(f'{y_col} Trend', fontsize=14, fontweight='bold')
            ax.grid(alpha=0.3)
            
            # Generate explanation
            if len(y_values) > 1:
                trend = "increasing" if y_values[-1] > y_values[0] else "decreasing"
                change_pct = ((y_values[-1] - y_values[0]) / y_values[0] * 100) if y_values[0] != 0 else 0
                explanation = f"This line chart shows the trend of '{y_col}' over {'time' if x_col else 'the data sequence'}. The trend is {trend} with a change of {change_pct:.1f}%. This helps identify patterns and fluctuations in the data."
            else:
                explanation = f"This line chart displays the values of '{y_col}' across the dataset."
                
        else:
            plt.close(fig)
            return None
        
        plt.tight_layout()
        plt.savefig(chart_path, dpi=150, bbox_inches='tight', facecolor='white')
        plt.close()
        
        # Return the URL path (relative to static files)
        return {
            "image_url": f"/api/v1/analytics/charts/{dataset_id}_{chart_type}_{chart_id}.png",
            "explanation": explanation,
            "chart_id": f"{dataset_id}_{chart_type}_{chart_id}"
        }
        
    except Exception as e:
        print(f"Error generating chart: {e}")
        import traceback
        traceback.print_exc()
        return None


def _generate_explanation(df: pd.DataFrame, chart_type: str, column: str = None, x_col: str = None, y_col: str = None) -> str:
    """Generate explanation based on chart type and data"""
    if chart_type == "bar" and column:
        try:
            value_counts = df[column].value_counts().head(10)
            total = sum(value_counts.values)
            top_pct = (value_counts.values[0] / total * 100) if total > 0 else 0
            return f"This bar chart shows the distribution of categories in '{column}'. The most common value is '{value_counts.index[0]}' with {top_pct:.1f}% of the total ({value_counts.values[0]} occurrences). This helps identify dominant categories in your dataset."
        except:
            return f"This bar chart shows the distribution of categories in '{column}'."
    elif chart_type == "histogram" and column:
        try:
            data = df[column].dropna()
            mean_val = data.mean()
            median_val = data.median()
            std_val = data.std()
            return f"This histogram shows the frequency distribution of '{column}'. The data has a mean of {mean_val:.2f} and median of {median_val:.2f}. The standard deviation is {std_val:.2f}, indicating the spread of values around the mean."
        except:
            return f"This histogram shows the frequency distribution of '{column}'."
    elif chart_type == "line" and x_col and y_col:
        try:
            y_values = df[y_col].dropna().tolist()[:30]
            if len(y_values) > 1:
                trend = "increasing" if y_values[-1] > y_values[0] else "decreasing"
                change_pct = ((y_values[-1] - y_values[0]) / y_values[0] * 100) if y_values[0] != 0 else 0
                return f"This line chart shows the trend of '{y_col}' over {'time' if x_col else 'the data sequence'}. The trend is {trend} with a change of {change_pct:.1f}%. This helps identify patterns and fluctuations in the data."
            return f"This line chart displays the values of '{y_col}' across the dataset."
        except:
            return f"This line chart shows the trend of '{y_col}'."
    return "Data visualization chart."


@router.get("/charts/{chart_filename}")
async def get_chart_image(chart_filename: str):
    """Serve chart images"""
    chart_path = CHARTS_DIR / chart_filename
    if chart_path.exists():
        return FileResponse(path=str(chart_path), media_type='image/png')
    raise HTTPException(status_code=404, detail="Chart not found")


@router.get("/{dataset_id}")
async def get_analytics(dataset_id: str):
    """
    Professional Analytics Endpoint - MAIN FEATURE
    
    Returns:
    1. Data Summary: rows, columns, numeric_columns, categorical_columns, datetime_columns, missing_values
    2. Statistical Summary: mean, median, min, max, std, variance for each numeric column
    3. Auto Graph Detection: Histogram, Bar Chart, Line Chart based on data types
    """
    import os
    from pathlib import Path
    
    # Get current working directory and use absolute path
    cwd = os.getcwd()
    upload_dir = Path(cwd) / "uploads"
    file_path = None
    
    # Check for cleaned version first
    cleaned_path = upload_dir / f"{dataset_id}_cleaned.csv"
    if cleaned_path.exists():
        file_path = str(cleaned_path)
    else:
        # Check for original version
        original_path = upload_dir / f"{dataset_id}.csv"
        if original_path.exists():
            file_path = str(original_path)
        else:
            # Check for xlsx file
            xlsx_path = upload_dir / f"{dataset_id}.xlsx"
            if xlsx_path.exists():
                file_path = str(xlsx_path)
            else:
                # Check any file with this ID prefix
                if upload_dir.exists():
                    try:
                        for f in os.listdir(str(upload_dir)):
                            if f.startswith(dataset_id):
                                file_path = str(upload_dir / f)
                                break
                    except:
                        pass
    
    if not file_path or not os.path.exists(file_path):
        raise HTTPException(status_code=404, detail=f"Dataset not found: {dataset_id}")
    
    try:
        if file_path.endswith('.csv'):
            df = pd.read_csv(file_path)
        else:
            df = pd.read_excel(file_path)
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error reading data: {str(e)}")
    
    # 1️⃣ DATA SUMMARY SECTION
    numeric_cols = df.select_dtypes(include=['int64', 'float64']).columns.tolist()
    categorical_cols = df.select_dtypes(include=['object']).columns.tolist()
    datetime_cols = df.select_dtypes(include=['datetime']).columns.tolist()
    
    # Try to detect datetime columns (also check categorical columns that might be dates)
    if not datetime_cols:
        for col in df.columns:
            try:
                if col not in numeric_cols:
                    df[col] = pd.to_datetime(df[col], errors='coerce')
                    if pd.notna(df[col]).any() and pd.notna(df[col]).sum() > len(df) * 0.3:
                        datetime_cols.append(col)
                        if col in categorical_cols:
                            categorical_cols.remove(col)
            except:
                pass
    
    # Calculate missing values
    missing_values = df.isnull().sum().to_dict()
    # Convert to regular Python int
    missing_values = {k: int(v) for k, v in missing_values.items()}
    
    summary = {
        "rows": len(df),
        "columns": len(df.columns),
        "numeric_columns": numeric_cols,
        "categorical_columns": categorical_cols,
        "datetime_columns": datetime_cols,
        "missing_values": missing_values
    }
    
    # 2️⃣ STATISTICAL SUMMARY (For Numeric Columns)
    statistics = {}
    for col in numeric_cols:
        statistics[col] = {
            "mean": float(df[col].mean()),
            "median": float(df[col].median()),
            "min": float(df[col].min()),
            "max": float(df[col].max()),
            "std": float(df[col].std()),
            "variance": float(df[col].var()),
            "q25": float(df[col].quantile(0.25)),
            "q75": float(df[col].quantile(0.75))
        }
    
    # 3️⃣ AUTO GRAPH DETECTION ENGINE
    charts = []
    
    # If Date + Numeric → Line Chart (Trend)
    if datetime_cols and numeric_cols:
        for date_col in datetime_cols:
            for num_col in numeric_cols[:3]:  # Limit to 3 charts
                try:
                    # Aggregate by date
                    df_sorted = df.sort_values(by=date_col)
                    x_values = df_sorted[date_col].dt.strftime('%Y-%m-%d').tolist()[:20]
                    y_values = df_sorted[num_col].tolist()[:20]
                    
                    # Generate explanation
                    if len(y_values) > 1:
                        trend = "increasing" if y_values[-1] > y_values[0] else "decreasing"
                        change_pct = ((y_values[-1] - y_values[0]) / y_values[0] * 100) if y_values[0] != 0 else 0
                        explanation = f"{num_col} is {trend} over time. Change: {change_pct:.1f}%"
                    else:
                        explanation = f"{num_col} trend over time"
                    
                    chart_data = {
                        "type": "line",
                        "title": f"{num_col} Trend",
                        "x": x_values,
                        "y": [float(v) for v in y_values],
                        "explanation": explanation,
                        "x_label": date_col,
                        "y_label": num_col
                    }
                    
                    # Generate actual chart image
                    try:
                        img_result = generate_chart_image(df, dataset_id, "line", x_col=date_col, y_col=num_col)
                        if img_result:
                            chart_data["image_url"] = img_result["image_url"]
                            chart_data["image_explanation"] = img_result["explanation"]
                        else:
                            print(f"Warning: generate_chart_image returned None for line chart")
                    except Exception as img_err:
                        print(f"Error generating line chart image: {img_err}")
                    
                    charts.append(chart_data)
                except Exception as e:
                    pass
    
    # If Categorical Only → Bar Chart
    if categorical_cols:
        for cat_col in categorical_cols[:4]:  # Limit to 4 charts
            try:
                value_counts = df[cat_col].value_counts().head(10)
                x_values = value_counts.index.tolist()
                y_values = value_counts.values.tolist()
                
                # Generate explanation
                total = sum(y_values)
                top_pct = (y_values[0] / total * 100) if total > 0 else 0
                explanation = f"'{x_values[0]}' is the most common value ({top_pct:.1f}% of total)"
                
                chart_data = {
                    "type": "bar",
                    "title": f"{cat_col} Distribution",
                    "x": [str(v) for v in x_values],
                    "y": [int(v) for v in y_values],
                    "explanation": explanation,
                    "x_label": cat_col,
                    "y_label": "Count"
                }
                
                # Generate actual chart image
                img_result = generate_chart_image(df, dataset_id, "bar", column=cat_col)
                if img_result:
                    chart_data["image_url"] = img_result["image_url"]
                    chart_data["image_explanation"] = img_result["explanation"]
                
                charts.append(chart_data)
            except Exception as e:
                pass
    
    # If Numeric Only → Histogram
    if numeric_cols:
        for num_col in numeric_cols[:4]:  # Limit to 4 charts
            try:
                # Create histogram bins
                hist_values, bin_edges = np.histogram(df[num_col].dropna(), bins=10)
                x_values = [f"{bin_edges[i]:.1f}-{bin_edges[i+1]:.1f}" for i in range(len(hist_values))]
                y_values = hist_values.tolist()
                
                # Generate explanation
                mean_val = df[num_col].mean()
                explanation = f"Distribution centered around {mean_val:.1f}. Most values fall in the middle range."
                
                chart_data = {
                    "type": "histogram",
                    "title": f"{num_col} Distribution",
                    "x": x_values,
                    "y": [int(v) for v in y_values],
                    "explanation": explanation,
                    "x_label": num_col,
                    "y_label": "Frequency"
                }
                
                # Generate actual chart image
                img_result = generate_chart_image(df, dataset_id, "histogram", column=num_col)
                if img_result:
                    chart_data["image_url"] = img_result["image_url"]
                    chart_data["image_explanation"] = img_result["explanation"]
                
                charts.append(chart_data)
            except Exception as e:
                pass
    
    # Generate Line Chart from numeric data if no datetime columns
    if not datetime_cols and numeric_cols:
        for num_col in numeric_cols[:2]:
            try:
                y_values = df[num_col].dropna().tolist()[:20]
                x_values = [f"Point {i+1}" for i in range(len(y_values))]
                
                if len(y_values) > 1:
                    trend = "increasing" if y_values[-1] > y_values[0] else "decreasing"
                    change_pct = ((y_values[-1] - y_values[0]) / y_values[0] * 100) if y_values[0] != 0 else 0
                    explanation = f"{num_col} shows a {trend} trend. Total change: {change_pct:.1f}%. This helps identify patterns in the data sequence."
                else:
                    explanation = f"Sequential view of {num_col} values."
                
                charts.append({
                    "type": "line",
                    "title": f"{num_col} Trend Analysis",
                    "x": x_values,
                    "y": [float(v) for v in y_values],
                    "explanation": explanation,
                    "x_label": "Sequence",
                    "y_label": num_col
                })
            except Exception as e:
                pass
    
    # Also try to convert categorical numeric-looking columns to numeric for charts
    if not charts or len(charts) < 2:
        for col in categorical_cols:
            try:
                # Try to convert to numeric
                numeric_vals = pd.to_numeric(df[col], errors='coerce')
                valid_vals = numeric_vals.dropna()
                if len(valid_vals) > len(df) * 0.5:  # At least 50% should be numeric
                    y_values = valid_vals.tolist()[:20]
                    x_values = [f"{col}_{i+1}" for i in range(len(y_values))]
                    
                    if len(y_values) > 1:
                        trend = "increasing" if y_values[-1] > y_values[0] else "decreasing"
                        explanation = f"{col} shows a {trend} pattern across records. This reveals how values progress in the dataset."
                    else:
                        explanation = f"Sequential view of {col} values."
                    
                    charts.append({
                        "type": "line",
                        "title": f"{col} Trend",
                        "x": x_values,
                        "y": [float(v) for v in y_values],
                        "explanation": explanation,
                        "x_label": "Index",
                        "y_label": col
                    })
                    if len(charts) >= 4: break
            except:
                pass
    
    # If still no line chart, try creating one from any numeric-looking column
    if not any(c.get('type') == 'line' for c in charts):
        for col in df.columns:
            try:
                col_data = pd.to_numeric(df[col], errors='coerce').dropna()
                if len(col_data) > 0:
                    y_values = col_data.tolist()[:20]
                    x_values = [f"Row {i+1}" for i in range(len(y_values))]
                    trend = "increasing" if len(y_values) > 1 and y_values[-1] > y_values[0] else "varying"
                    explanation = f"This line chart shows the {trend} pattern of {col} across data rows, revealing trends and fluctuations."
                    charts.append({
                        "type": "line",
                        "title": f"{col} Over Rows",
                        "x": x_values,
                        "y": [float(v) for v in y_values],
                        "explanation": explanation,
                        "x_label": "Row Number",
                        "y_label": col
                    })
                    break
            except:
                pass

    return clean_dict({
        "summary": summary,
        "statistics": statistics,
        "charts": charts
    })


@router.get("/stats/{dataset_id}")
async def get_analytics_stats(dataset_id: str):
    """
    Professional Analytics Endpoint - MAIN FEATURE
    
    Returns:
    1. Data Summary: rows, columns, numeric_columns, categorical_columns, datetime_columns
    2. Statistical Summary: mean, median, min, max, std for each numeric column
    3. Auto Graph Detection: Histogram, Bar Chart, Line Chart based on data types
    """
    from app.api.v1.endpoints.dataset import datasets_storage
    from app.api.v1.endpoints.cleaning import cleaned_datasets
    
    # Try to get cleaned data first, then original
    file_path = None
    if dataset_id in cleaned_datasets:
        file_path = cleaned_datasets[dataset_id]['file_path']
    elif dataset_id in datasets_storage:
        file_path = datasets_storage[dataset_id]['file_path']
    else:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    try:
        df = pd.read_csv(file_path)
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error reading data: {str(e)}")
    
    # 1️⃣ DATA SUMMARY SECTION
    numeric_cols = df.select_dtypes(include=['int64', 'float64']).columns.tolist()
    categorical_cols = df.select_dtypes(include=['object']).columns.tolist()
    datetime_cols = df.select_dtypes(include=['datetime']).columns.tolist()
    
    # Try to detect datetime columns
    if not datetime_cols:
        for col in df.columns:
            if col not in numeric_cols and col not in categorical_cols:
                try:
                    df[col] = pd.to_datetime(df[col])
                    if pd.notna(df[col]).any():
                        datetime_cols.append(col)
                except:
                    pass
    
    summary = {
        "rows": len(df),
        "columns": len(df.columns),
        "numeric_columns": numeric_cols,
        "categorical_columns": categorical_cols,
        "datetime_columns": datetime_cols
    }
    
    # 2️⃣ STATISTICAL SUMMARY (For Numeric Columns)
    statistics = {}
    for col in numeric_cols:
        statistics[col] = {
            "mean": float(df[col].mean()),
            "median": float(df[col].median()),
            "min": float(df[col].min()),
            "max": float(df[col].max()),
            "std": float(df[col].std()),
            "q25": float(df[col].quantile(0.25)),
            "q75": float(df[col].quantile(0.75))
        }
    
    # 3️⃣ AUTO GRAPH DETECTION ENGINE
    charts = []
    
    # If Date + Numeric → Line Chart (Trend)
    if datetime_cols and numeric_cols:
        for date_col in datetime_cols:
            for num_col in numeric_cols[:3]:  # Limit to 3 charts
                try:
                    # Aggregate by date
                    df_sorted = df.sort_values(by=date_col)
                    x_values = df_sorted[date_col].dt.strftime('%Y-%m-%d').tolist()[:20]
                    y_values = df_sorted[num_col].tolist()[:20]
                    
                    # Generate explanation
                    if len(y_values) > 1:
                        trend = "increasing" if y_values[-1] > y_values[0] else "decreasing"
                        change_pct = ((y_values[-1] - y_values[0]) / y_values[0] * 100) if y_values[0] != 0 else 0
                        explanation = f"{num_col} is {trend} over time. Change: {change_pct:.1f}%"
                    else:
                        explanation = f"{num_col} trend over time"
                    
                    charts.append({
                        "type": "line",
                        "title": f"{num_col} Trend",
                        "x": x_values,
                        "y": [float(v) for v in y_values],
                        "explanation": explanation,
                        "x_label": date_col,
                        "y_label": num_col
                    })
                except Exception as e:
                    pass
    
    # If Categorical Only → Bar Chart
    if categorical_cols:
        for cat_col in categorical_cols[:4]:  # Limit to 4 charts
            try:
                value_counts = df[cat_col].value_counts().head(10)
                x_values = value_counts.index.tolist()
                y_values = value_counts.values.tolist()
                
                # Generate explanation
                total = sum(y_values)
                top_pct = (y_values[0] / total * 100) if total > 0 else 0
                explanation = f"'{x_values[0]}' is the most common value ({top_pct:.1f}% of total)"
                
                charts.append({
                    "type": "bar",
                    "title": f"{cat_col} Distribution",
                    "x": [str(v) for v in x_values],
                    "y": [int(v) for v in y_values],
                    "explanation": explanation,
                    "x_label": cat_col,
                    "y_label": "Count"
                })
            except Exception as e:
                pass
    
    # If Numeric Only → Histogram
    if numeric_cols:
        for num_col in numeric_cols[:4]:  # Limit to 4 charts
            try:
                # Create histogram bins
                hist_values, bin_edges = np.histogram(df[num_col].dropna(), bins=10)
                x_values = [f"{bin_edges[i]:.1f}-{bin_edges[i+1]:.1f}" for i in range(len(hist_values))]
                y_values = hist_values.tolist()
                
                # Generate explanation
                mean_val = df[num_col].mean()
                explanation = f"Distribution centered around {mean_val:.1f}. Most values fall in the middle range."
                
                charts.append({
                    "type": "histogram",
                    "title": f"{num_col} Distribution",
                    "x": x_values,
                    "y": [int(v) for v in y_values],
                    "explanation": explanation,
                    "x_label": num_col,
                    "y_label": "Frequency"
                })
            except Exception as e:
                pass
    
    # If multiple numeric columns → Correlation heatmap data
    if len(numeric_cols) >= 2:
        try:
            corr_matrix = df[numeric_cols].corr()
            charts.append({
                "type": "correlation",
                "title": "Correlation Matrix",
                "columns": numeric_cols,
                "data": corr_matrix.values.tolist(),
                "explanation": "Shows relationships between numeric variables. Values close to 1 or -1 indicate strong correlation."
            })
        except:
            pass
    
    return clean_dict({
        "summary": summary,
        "statistics": statistics,
        "charts": charts
    })


@router.get("/summary/{dataset_id}")
async def get_dataset_summary(dataset_id: str):
    """Get quick dataset summary"""
    from app.api.v1.endpoints.dataset import datasets_storage
    
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset = datasets_storage[dataset_id]
    return {
        "dataset_id": dataset_id,
        "file_name": dataset['file_name'],
        "rows": dataset['rows'],
        "columns": dataset['columns'],
        "data_types": dataset['data_types']
    }


@router.get("/distribution/{dataset_id}")
async def get_distribution(dataset_id: str, column: str, bins: int = 10):
    """Get data distribution for a specific column"""
    from app.api.v1.endpoints.dataset import datasets_storage
    
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset = datasets_storage[dataset_id]
    file_path = dataset['file_path']
    
    try:
        df = pd.read_csv(file_path)
        
        if column not in df.columns:
            raise HTTPException(status_code=400, detail=f"Column {column} not found")
        
        if df[column].dtype in ['int64', 'float64']:
            hist_values, bin_edges = np.histogram(df[column].dropna(), bins=bins)
            return {
                "column": column,
                "type": "numeric",
                "bins": bin_edges.tolist(),
                "counts": hist_values.tolist()
            }
        else:
            value_counts = df[column].value_counts()
            return {
                "column": column,
                "type": "categorical",
                "values": value_counts.index.tolist(),
                "counts": value_counts.values.tolist()
            }
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error: {str(e)}")


@router.get("/correlation/{dataset_id}")
async def get_correlation(dataset_id: str):
    """Get correlation matrix for numeric columns"""
    from app.api.v1.endpoints.dataset import datasets_storage
    
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset = datasets_storage[dataset_id]
    file_path = dataset['file_path']
    
    try:
        df = pd.read_csv(file_path)
        numeric_cols = df.select_dtypes(include=['int64', 'float64']).columns.tolist()
        
        if len(numeric_cols) < 2:
            return {"message": "Not enough numeric columns for correlation"}
        
        corr_matrix = df[numeric_cols].corr()
        
        return {
            "columns": numeric_cols,
            "correlation": corr_matrix.values.tolist()
        }
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error: {str(e)}")


@router.get("/charts/{dataset_id}")
async def get_chart_recommendations(dataset_id: str):
    """Get chart recommendations based on data types"""
    from app.api.v1.endpoints.dataset import datasets_storage
    
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset = datasets_storage[dataset_id]
    data_types = dataset['data_types']
    
    recommendations = []
    
    # Recommend based on data types
    if data_types.get('datetime') and data_types.get('numeric'):
        recommendations.append({
            "type": "line",
            "reason": "Date and numeric columns detected - ideal for trend analysis"
        })
    
    if data_types.get('categorical'):
        recommendations.append({
            "type": "bar",
            "reason": "Categorical columns detected - ideal for distribution analysis"
        })
    
    if data_types.get('numeric'):
        recommendations.append({
            "type": "histogram",
            "reason": "Numeric columns detected - ideal for frequency distribution"
        })
    
    return {"recommendations": recommendations}
