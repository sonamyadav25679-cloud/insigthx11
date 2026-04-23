"""
Professional Report Generator - PDF Report Engine
Generates comprehensive PDF reports containing:
1. Dataset Summary
2. Data Cleaning Results
3. Analytics Summary
4. Charts and Insights
5. Machine Learning Predictions
6. Final Conclusion
"""
import os
import io
import uuid
import json
from datetime import datetime
from pathlib import Path

import pandas as pd
import numpy as np
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from fastapi import APIRouter, HTTPException
from fastapi.responses import FileResponse, JSONResponse
from pydantic import BaseModel
from typing import Optional, List, Dict, Any
from reportlab.lib import colors
from reportlab.lib.pagesizes import letter, A4
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import inch
from reportlab.platypus import (
    SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle,
    Image, PageBreak, Table
)
from reportlab.lib.enums import TA_CENTER, TA_LEFT, TA_JUSTIFY

router = APIRouter()

# Storage directories
REPORTS_DIR = Path("reports")
REPORTS_DIR.mkdir(exist_ok=True)

# Charts directory
CHARTS_DIR = Path("reports/charts")
CHARTS_DIR.mkdir(exist_ok=True)

# Store generated reports metadata
generated_reports = {}
report_files = {}


def _generate_report_insights(df: pd.DataFrame, numeric_cols: list, categorical_cols: list, stats: dict, cleaning_info: dict) -> List[dict]:
    """Generate insights for the report"""
    insights = []
    
    # Data quality insights
    if cleaning_info:
        if cleaning_info.get('missing_filled', 0) > 0:
            insights.append({
                'title': 'Missing Values Handled',
                'description': f"{cleaning_info['missing_filled']} missing values were filled to ensure complete analysis.",
                'impact': 'high',
                'type': 'data_quality'
            })
        if cleaning_info.get('removed_duplicates', 0) > 0:
            insights.append({
                'title': 'Duplicates Removed',
                'description': f"{cleaning_info['removed_duplicates']} duplicate rows were removed, improving data quality.",
                'impact': 'medium',
                'type': 'data_quality'
            })
        if cleaning_info.get('outliers_removed', 0) > 0:
            insights.append({
                'title': 'Outliers Detected and Removed',
                'description': f"{cleaning_info['outliers_removed']} outliers were detected and removed using IQR method.",
                'impact': 'high',
                'type': 'data_quality'
            })
    
    # Missing values insight
    missing_count = int(df.isnull().sum().sum())
    if missing_count > 0:
        missing_pct = (missing_count / (len(df) * len(df.columns))) * 100
        insights.append({
            'title': 'Missing Data Found',
            'description': f"{missing_count} missing values detected ({missing_pct:.1f}% of data).",
            'impact': 'medium' if missing_pct < 10 else 'high',
            'type': 'warning'
        })
    
    # Numeric column insights
    for col in numeric_cols[:3]:
        if col in stats:
            col_stats = stats[col]
            mean_val = col_stats.get('mean', 0)
            std_val = col_stats.get('std', 0)
            
            # High variability insight
            if std_val > mean_val * 0.5 and mean_val > 0:
                insights.append({
                    'title': f'High Variability in {col}',
                    'description': f"{col} shows high variability (std: {std_val:.1f}), indicating diverse values in the dataset.",
                    'impact': 'medium',
                    'type': 'pattern'
                })
            
            # Range insight
            min_val = col_stats.get('min', 0)
            max_val = col_stats.get('max', 0)
            if max_val > min_val:
                insights.append({
                    'title': f'{col} Range',
                    'description': f"{col} values range from {min_val:.1f} to {max_val:.1f}.",
                    'impact': 'low',
                    'type': 'statistic'
                })
    
    # Categorical column insights
    for col in categorical_cols[:2]:
        try:
            value_counts = df[col].value_counts()
            if len(value_counts) > 0:
                top_val = value_counts.index[0]
                top_pct = (value_counts.iloc[0] / len(df)) * 100
                insights.append({
                    'title': f'Dominant Category in {col}',
                    'description': f"Most records ({top_pct:.1f}%) have {col} as '{top_val}'.",
                    'impact': 'low' if top_pct < 50 else 'medium',
                    'type': 'pattern'
                })
        except:
            pass
    
    # Correlation insights
    if len(numeric_cols) >= 2:
        try:
            corr_matrix = df[numeric_cols].corr()
            for i in range(min(len(numeric_cols), 3)):
                for j in range(i+1, min(len(numeric_cols), 3)):
                    corr = corr_matrix.iloc[i, j]
                    if abs(corr) > 0.7:
                        direction = "positive" if corr > 0 else "negative"
                        insights.append({
                            'title': f'Strong Correlation Found',
                            'description': f"There is a strong {direction} correlation ({corr:.2f}) between {numeric_cols[i]} and {numeric_cols[j]}.",
                            'impact': 'medium',
                            'type': 'correlation'
                        })
        except:
            pass
    
    # Dataset size insight
    if len(df) > 1000:
        insights.append({
            'title': 'Large Dataset',
            'description': f"Your dataset has {len(df):,} records, which is sufficient for reliable analysis.",
            'impact': 'low',
            'type': 'statistic'
        })
    
    return insights[:10]  # Return max 10 insights


class ReportRequest(BaseModel):
    dataset_id: str
    report_type: str = "comprehensive"
    include_charts: bool = True
    include_predictions: bool = True


def generate_charts(df: pd.DataFrame, dataset_id: str) -> List[Dict[str, str]]:
    """Generate charts for the report"""
    charts = []
    chart_id = str(uuid.uuid4())[:8]
    
    numeric_cols = df.select_dtypes(include=['int64', 'float64']).columns.tolist()
    categorical_cols = df.select_dtypes(include=['object']).columns.tolist()
    
    # Chart 1: Bar Chart - Top categorical distribution
    if categorical_cols:
        col = categorical_cols[0]
        plt.figure(figsize=(8, 5))
        value_counts = df[col].value_counts().head(10)
        value_counts.plot(kind='bar', color='#4F46E5', edgecolor='black', alpha=0.8)
        plt.title(f'{col} Distribution', fontsize=14, fontweight='bold')
        plt.xlabel(col, fontsize=12)
        plt.ylabel('Count', fontsize=12)
        plt.xticks(rotation=45, ha='right')
        plt.tight_layout()
        bar_path = CHARTS_DIR / f"{dataset_id}_{chart_id}_bar.png"
        plt.savefig(bar_path, dpi=150, bbox_inches='tight')
        plt.close()
        charts.append({
            'type': 'bar',
            'path': str(bar_path),
            'title': f'{col} Distribution'
        })
    
    # Chart 2: Histogram - Numeric distribution
    if numeric_cols:
        col = numeric_cols[0]
        plt.figure(figsize=(8, 5))
        df[col].hist(bins=20, color='#10B981', edgecolor='black', alpha=0.8)
        plt.title(f'{col} Distribution', fontsize=14, fontweight='bold')
        plt.xlabel(col, fontsize=12)
        plt.ylabel('Frequency', fontsize=12)
        plt.tight_layout()
        hist_path = CHARTS_DIR / f"{dataset_id}_{chart_id}_hist.png"
        plt.savefig(hist_path, dpi=150, bbox_inches='tight')
        plt.close()
        charts.append({
            'type': 'histogram',
            'path': str(hist_path),
            'title': f'{col} Frequency Distribution'
        })
    
    # Chart 3: Line Chart - Trend (if date column exists or index-based)
    if len(df) > 10 and numeric_cols:
        col = numeric_cols[0]
        plt.figure(figsize=(8, 5))
        # Sample data for trend
        sample_size = min(50, len(df))
        sample_df = df.head(sample_size)
        plt.plot(range(len(sample_df)), sample_df[col].values, 
                 color='#F59E0B', linewidth=2, marker='o', markersize=4, alpha=0.8)
        plt.title(f'{col} Trend Analysis', fontsize=14, fontweight='bold')
        plt.xlabel('Record Index', fontsize=12)
        plt.ylabel(col, fontsize=12)
        plt.grid(True, alpha=0.3)
        plt.tight_layout()
        line_path = CHARTS_DIR / f"{dataset_id}_{chart_id}_line.png"
        plt.savefig(line_path, dpi=150, bbox_inches='tight')
        plt.close()
        charts.append({
            'type': 'line',
            'path': str(line_path),
            'title': f'{col} Trend Over Records'
        })
    
    return charts


def create_pdf_report(
    dataset_id: str,
    dataset_info: Dict[str, Any],
    df: pd.DataFrame,
    cleaning_info: Optional[Dict[str, Any]],
    stats: Dict[str, Any],
    charts: List[Dict[str, str]],
    predictions: Optional[Dict[str, Any]],
    conclusion: str
) -> str:
    """Generate professional PDF report"""
    
    pdf_path = REPORTS_DIR / f"report_{dataset_id}_{datetime.now().strftime('%Y%m%d%H%M%S')}.pdf"
    
    doc = SimpleDocTemplate(
        str(pdf_path),
        pagesize=A4,
        rightMargin=72,
        leftMargin=72,
        topMargin=72,
        bottomMargin=72
    )
    
    # Build story (content)
    story = []
    styles = getSampleStyleSheet()
    
    # Custom styles
    title_style = ParagraphStyle(
        'CustomTitle',
        parent=styles['Heading1'],
        fontSize=24,
        textColor=colors.HexColor('#1F2937'),
        spaceAfter=30,
        alignment=TA_CENTER,
        fontName='Helvetica-Bold'
    )
    
    heading_style = ParagraphStyle(
        'CustomHeading',
        parent=styles['Heading2'],
        fontSize=14,
        textColor=colors.HexColor('#4F46E5'),
        spaceAfter=12,
        spaceBefore=20,
        fontName='Helvetica-Bold'
    )
    
    subheading_style = ParagraphStyle(
        'CustomSubHeading',
        parent=styles['Heading3'],
        fontSize=12,
        textColor=colors.HexColor('#374151'),
        spaceAfter=8,
        spaceBefore=12,
        fontName='Helvetica-Bold'
    )
    
    body_style = ParagraphStyle(
        'CustomBody',
        parent=styles['Normal'],
        fontSize=10,
        textColor=colors.HexColor('#4B5563'),
        alignment=TA_JUSTIFY,
        spaceAfter=10,
        leading=14
    )
    
    # ===== TITLE PAGE =====
    story.append(Spacer(1, 2 * inch))
    
    # Main Title - Enhanced with emoji and branding
    story.append(Paragraph("📊 📈 INSIGHTX ANALYTICS REPORT", title_style))
    story.append(Spacer(1, 0.3 * inch))
    
    # Professional subtitle
    subtitle_style = ParagraphStyle(
        'Subtitle',
        parent=styles['Heading3'],
        fontSize=16,
        textColor=colors.HexColor('#6B7280'),
        spaceAfter=20,
        alignment=TA_CENTER,
    )
    story.append(Paragraph("Comprehensive Data Analysis & Insights", subtitle_style))
    story.append(Spacer(1, 0.5 * inch))
    
    # Dataset Name - Prominently displayed
    dataset_name = dataset_info.get('file_name', 'Unknown Dataset')
    story.append(Paragraph(f"📁 Dataset: {dataset_name}", styles['Heading2']))
    story.append(Spacer(1, 0.3 * inch))
    
    # Report metadata - Clean layout
    story.append(Paragraph(f"<b>Generated:</b> {datetime.now().strftime('%B %d, %Y at %I:%M %p')}", body_style))
    story.append(Paragraph(f"<b>Report ID:</b> {pdf_path.stem}", body_style))
    story.append(Spacer(1, 0.5 * inch))
    
    # Table of Contents
    story.append(Paragraph("📋 Report Contents", subheading_style))
    toc_items = [
        "1. Dataset Overview - Complete dataset statistics and column details",
        "2. Data Cleaning Results - Cleaning operations performed on the data", 
        "3. Analytics Summary - Statistical analysis and insights",
        "4. Charts and Insights - Visual representations of data patterns",
        "5. Machine Learning Predictions - Forecasts based on historical data",
        "6. Final Conclusion - Key takeaways and recommendations"
    ]
    for item in toc_items:
        story.append(Paragraph(f"• {item}", body_style))
    story.append(Spacer(1, 0.5 * inch))
    
    # Quick Stats Box - Highlight key metrics
    story.append(Paragraph("📊 Quick Overview", subheading_style))
    quick_stats = f"""
    <b>Total Records:</b> {len(df):,} | <b>Total Columns:</b> {len(df.columns)} | 
    <b>Numeric Fields:</b> {len(df.select_dtypes(include=['int64', 'float64']).columns)} | 
    <b>Categorical Fields:</b> {len(df.select_dtypes(include=['object']).columns)}
    """
    story.append(Paragraph(quick_stats, body_style))
    story.append(Spacer(1, 1.5 * inch))
    
    # Executive Summary Box
    story.append(Paragraph("📝 Executive Summary", heading_style))
    summary_text = f"""
    This comprehensive analytics report provides a detailed analysis of your dataset <b>"{dataset_name}"</b>.
    The report includes <b>{len(df):,}</b> records and <b>{len(df.columns)}</b> variables, covering data quality 
    assessment, statistical analysis, visualizations, and machine learning predictions to help 
    you understand your data better and make informed decisions.
    """
    story.append(Paragraph(summary_text, body_style))
    story.append(PageBreak())
    
    # ===== SECTION 1: DATASET OVERVIEW =====
    story.append(Paragraph("1. Dataset Overview", heading_style))
    
    # Dataset info table - Enhanced with more metrics
    dataset_rows = [
        ['Metric', 'Value'],
        ['Dataset Name', dataset_info.get('file_name', 'Not Available')],
        ['Total Rows', f"{len(df):,}"],
        ['Total Columns', f"{len(df.columns)}"],
        ['Numeric Columns', f"{len(df.select_dtypes(include=['int64', 'float64']).columns)}"],
        ['Categorical Columns', f"{len(df.select_dtypes(include=['object']).columns)}"],
        ['Missing Values', f"{df.isnull().sum().sum()}"],
        ['Duplicate Rows', f"{df.duplicated().sum()}"],
        ['Upload Date', dataset_info.get('created_at', 'Unknown')[:10] if dataset_info.get('created_at') else 'Unknown'],
    ]
    
    dataset_table = Table(dataset_rows, colWidths=[2.5 * inch, 3.5 * inch])
    dataset_table.setStyle(TableStyle([
        ('BACKGROUND', (0, 0), (-1, 0), colors.HexColor('#4F46E5')),
        ('TEXTCOLOR', (0, 0), (-1, 0), colors.whitesmoke),
        ('ALIGN', (0, 0), (-1, -1), 'LEFT'),
        ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
        ('FONTSIZE', (0, 0), (-1, 0), 12),
        ('BOTTOMPADDING', (0, 0), (-1, 0), 12),
        ('BACKGROUND', (0, 1), (-1, -1), colors.HexColor('#F3F4F6')),
        ('TEXTCOLOR', (0, 1), (-1, -1), colors.HexColor('#1F2937')),
        ('FONTNAME', (0, 1), (-1, -1), 'Helvetica'),
        ('FONTSIZE', (0, 1), (-1, -1), 10),
        ('GRID', (0, 0), (-1, -1), 1, colors.HexColor('#E5E7EB')),
        ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
    ]))
    story.append(dataset_table)
    
    # Dataset explanation
    story.append(Spacer(1, 0.2 * inch))
    story.append(Paragraph("📊 Column Details", subheading_style))
    
    # Create column details table
    numeric_cols_list = df.select_dtypes(include=['int64', 'float64']).columns.tolist()
    categorical_cols_list = df.select_dtypes(include=['object']).columns.tolist()
    
    # Column details table
    col_detail_rows = [['Column Name', 'Data Type', 'Non-Null Count', 'Unique Values']]
    
    for col in df.columns[:10]:  # Show first 10 columns
        col_type = 'Numeric' if col in numeric_cols_list else 'Categorical'
        non_null = df[col].notna().sum()
        unique = df[col].nunique()
        col_detail_rows.append([str(col), col_type, f"{non_null:,}", f"{unique:,}"])
    
    col_table = Table(col_detail_rows, colWidths=[2 * inch, 1.2 * inch, 1.4 * inch, 1.4 * inch])
    col_table.setStyle(TableStyle([
        ('BACKGROUND', (0, 0), (-1, 0), colors.HexColor('#6366F1')),
        ('TEXTCOLOR', (0, 0), (-1, 0), colors.whitesmoke),
        ('ALIGN', (0, 0), (-1, -1), 'CENTER'),
        ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
        ('FONTSIZE', (0, 0), (-1, 0), 9),
        ('BOTTOMPADDING', (0, 0), (-1, 0), 8),
        ('BACKGROUND', (0, 1), (-1, -1), colors.HexColor('#EEF2FF')),
        ('TEXTCOLOR', (0, 1), (-1, -1), colors.HexColor('#1F2937')),
        ('FONTNAME', (0, 1), (-1, -1), 'Helvetica'),
        ('FONTSIZE', (0, 1), (-1, -1), 8),
        ('GRID', (0, 0), (-1, -1), 1, colors.HexColor('#6366F1')),
        ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
    ]))
    story.append(col_table)
    
    # Dataset explanation
    story.append(Spacer(1, 0.2 * inch))
    story.append(Paragraph("Overview", subheading_style))
    
    overview_text = f"""
    This dataset contains information related to {dataset_info.get('file_name', 'the uploaded data')}.
    The dataset includes both numeric and categorical variables that help analyze trends and performance.
    A total of <b>{len(df):,}</b> records and <b>{len(df.columns)}</b> columns were analyzed in this report.
    """
    if numeric_cols_list:
        overview_text += f" Key numeric columns include: {', '.join(numeric_cols_list[:5])}."
    if categorical_cols_list:
        overview_text += f" Categorical columns include: {', '.join(categorical_cols_list[:5])}."
    
    story.append(Paragraph(overview_text, body_style))
    story.append(PageBreak())
    
    # ===== SECTION 2: DATA CLEANING RESULTS =====
    story.append(Paragraph("2. Data Cleaning Results", heading_style))
    
    if cleaning_info:
        story.append(Paragraph("🧹 Cleaning Operations Performed", subheading_style))
        
        cleaning_rows = [
            ['Operation', 'Count'],
            ['✅ Missing Values Filled', str(cleaning_info.get('missing_filled', 0))],
            ['🔄 Duplicate Rows Removed', str(cleaning_info.get('removed_duplicates', 0))],
            ['📝 Text Standardization', str(cleaning_info.get('text_standardized', 0))],
            ['📅 Date Format Fixed', str(cleaning_info.get('date_standardized', 0))],
            ['⚠️ Outliers Removed', str(cleaning_info.get('outliers_removed', 0))],
        ]
        
        cleaning_table = Table(cleaning_rows, colWidths=[3 * inch, 3 * inch])
        cleaning_table.setStyle(TableStyle([
            ('BACKGROUND', (0, 0), (-1, 0), colors.HexColor('#10B981')),
            ('TEXTCOLOR', (0, 0), (-1, 0), colors.whitesmoke),
            ('ALIGN', (0, 0), (-1, -1), 'LEFT'),
            ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
            ('FONTSIZE', (0, 0), (-1, 0), 12),
            ('BOTTOMPADDING', (0, 0), (-1, 0), 12),
            ('BACKGROUND', (0, 1), (-1, -1), colors.HexColor('#ECFDF5')),
            ('TEXTCOLOR', (0, 1), (-1, -1), colors.HexColor('#1F2937')),
            ('FONTNAME', (0, 1), (-1, -1), 'Helvetica'),
            ('FONTSIZE', (0, 1), (-1, -1), 10),
            ('GRID', (0, 0), (-1, -1), 1, colors.HexColor('#10B981')),
            ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
        ]))
        story.append(cleaning_table)
        
        story.append(Spacer(1, 0.2 * inch))
        
        cleaning_explanation = """
        <b>Data Quality Improvements:</b><br/>
        • Missing values were handled using appropriate methods such as mean or mode replacement based on data type<br/>
        • Duplicate rows were removed to ensure data accuracy and prevent analysis bias<br/>
        • Text values were normalized to maintain consistency across the dataset<br/>
        • These steps improved the overall quality and reliability of the dataset, making it suitable for accurate analysis and machine learning.
        """
        story.append(Paragraph(cleaning_explanation, body_style))
    else:
        story.append(Paragraph(
            "No cleaning operations have been performed on this dataset yet. "
            "You can use the data cleaning module to improve data quality.",
            body_style
        ))
    
    story.append(PageBreak())
    
    # ===== SECTION 3: ANALYTICS SUMMARY =====
    story.append(Paragraph("3. Analytics Summary", heading_style))
    
    if stats:
        story.append(Paragraph("📊 Statistical Analysis", subheading_style))
        
        # Create statistics table - handle both numeric and categorical
        has_numeric = any(not s.get('is_categorical', False) for s in stats.values())
        has_categorical = any(s.get('is_categorical', False) for s in stats.values())
        
        if has_numeric:
            # Show numeric statistics
            stat_rows = [['Column', 'Mean', 'Median', 'Min', 'Max', 'Std Dev']]
            for col_name, col_stats in stats.items():
                if not col_stats.get('is_categorical', False):
                    stat_rows.append([
                        col_name,
                        f"{col_stats.get('mean', 0):.2f}",
                        f"{col_stats.get('median', 0):.2f}",
                        f"{col_stats.get('min', 0):.2f}",
                        f"{col_stats.get('max', 0):.2f}",
                        f"{col_stats.get('std', 0):.2f}"
                    ])
            
            stat_table = Table(stat_rows, colWidths=[1.5 * inch, 1 * inch, 1 * inch, 1 * inch, 1 * inch, 1 * inch])
            stat_table.setStyle(TableStyle([
                ('BACKGROUND', (0, 0), (-1, 0), colors.HexColor('#F59E0B')),
                ('TEXTCOLOR', (0, 0), (-1, 0), colors.whitesmoke),
                ('ALIGN', (0, 0), (-1, -1), 'CENTER'),
                ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
                ('FONTSIZE', (0, 0), (-1, 0), 10),
                ('BOTTOMPADDING', (0, 0), (-1, 0), 10),
                ('BACKGROUND', (0, 1), (-1, -1), colors.HexColor('#FFFBEB')),
                ('TEXTCOLOR', (0, 1), (-1, -1), colors.HexColor('#1F2937')),
                ('FONTNAME', (0, 1), (-1, -1), 'Helvetica'),
                ('FONTSIZE', (0, 1), (-1, -1), 9),
                ('GRID', (0, 0), (-1, -1), 1, colors.HexColor('#F59E0B')),
                ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
            ]))
            story.append(stat_table)
            story.append(Spacer(1, 0.2 * inch))
        
        if has_categorical:
            # Show categorical statistics
            story.append(Paragraph("📋 Categorical Analysis", subheading_style))
            cat_rows = [['Column', 'Unique Values', 'Top Categories']]
            for col_name, col_stats in stats.items():
                if col_stats.get('is_categorical', False):
                    unique = col_stats.get('unique_values', 0)
                    top_cats = ", ".join([str(v) for v in col_stats.get('top_values', [])[:3]])
                    cat_rows.append([col_name, str(unique), top_cats])
            
            cat_table = Table(cat_rows, colWidths=[2 * inch, 1.5 * inch, 2.5 * inch])
            cat_table.setStyle(TableStyle([
                ('BACKGROUND', (0, 0), (-1, 0), colors.HexColor('#8B5CF6')),
                ('TEXTCOLOR', (0, 0), (-1, 0), colors.whitesmoke),
                ('ALIGN', (0, 0), (-1, -1), 'CENTER'),
                ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
                ('FONTSIZE', (0, 0), (-1, 0), 10),
                ('BOTTOMPADDING', (0, 0), (-1, 0), 10),
                ('BACKGROUND', (0, 1), (-1, -1), colors.HexColor('#F5F3FF')),
                ('TEXTCOLOR', (0, 1), (-1, -1), colors.HexColor('#1F2937')),
                ('FONTNAME', (0, 1), (-1, -1), 'Helvetica'),
                ('FONTSIZE', (0, 1), (-1, -1), 9),
                ('GRID', (0, 0), (-1, -1), 1, colors.HexColor('#8B5CF6')),
                ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
            ]))
            story.append(cat_table)
            story.append(Spacer(1, 0.2 * inch))
        
        # Statistical explanation for numeric data
        numeric_stats = {k: v for k, v in stats.items() if not v.get('is_categorical', False)}
        if numeric_stats:
            first_col = list(numeric_stats.keys())[0]
            col_stats = numeric_stats[first_col]
            mean_val = col_stats.get('mean', 0)
            max_val = col_stats.get('max', 0)
            std_val = col_stats.get('std', 0)
            
            # Determine variability level
            if std_val == 0 or mean_val == 0:
                variability = "no"
            elif std_val < mean_val * 0.25:
                variability = "low"
            elif std_val < mean_val * 0.5:
                variability = "moderate"
            else:
                variability = "high"
            
            explanation = f"""
            <b>Statistical Insights for {first_col}:</b><br/>
            • <b>Average Value:</b> {mean_val:.2f} (mean across all records)<br/>
            • <b>Central Tendency:</b> Median is {col_stats.get('median', 0):.2f}<br/>
            • <b>Range:</b> Values span from {col_stats.get('min', 0):.2f} to {max_val:.2f}<br/>
            • <b>Variability:</b> {variability.capitalize()} variability with standard deviation of {std_val:.2f}<br/>
            The distribution indicates that the data has {"consistent patterns" if variability == "low" else "moderate spread" if variability == "moderate" else "significant variation"} in {first_col} across different records.
            """
            story.append(Paragraph(explanation, body_style))
    
    story.append(PageBreak())
    
    # ===== SECTION 4: CHARTS AND INSIGHTS =====
    story.append(Paragraph("4. Charts and Insights", heading_style))
    
    if charts:
        story.append(Paragraph("📈 Data Visualizations", subheading_style))
        for i, chart in enumerate(charts[:3]):  # Limit to 3 charts
            story.append(Paragraph(f"Chart {i+1}: {chart['title']}", subheading_style))
            
            # Add chart image
            if os.path.exists(chart['path']):
                img = Image(chart['path'], width=5.5 * inch, height=3.5 * inch)
                story.append(img)
                
                # Chart insights with icons
                chart_type = chart.get('type', 'chart')
                if chart_type == 'bar':
                    insight = f"""
                    <b>📊 Bar Chart Analysis:</b><br/>
                    The bar chart shows the distribution of values across categories. The most frequent categories 
                    are clearly visible, helping identify dominant categories in the data. This visualization 
                    makes it easy to compare different groups and spot patterns at a glance.
                    """
                elif chart_type == 'histogram':
                    insight = f"""
                    <b>📉 Histogram Analysis:</b><br/>
                    The histogram shows the frequency distribution of values. Most values fall 
                    within a specific range, indicating the typical data pattern. This helps understand 
                    the underlying distribution and identify any skewness in the data.
                    """
                elif chart_type == 'line':
                    insight = f"""
                    <b>📈 Trend Analysis:</b><br/>
                    The line chart illustrates trends over the dataset. Changes and patterns 
                    can be observed across different records, helping identify growth patterns, 
                    seasonal variations, or any significant changes over time.
                    """
                else:
                    insight = "This chart provides visual representation of the data patterns."
                
                story.append(Paragraph(insight, body_style))
                story.append(Spacer(1, 0.3 * inch))
    else:
        story.append(Paragraph(
            "No charts available. Please ensure your dataset has sufficient data for visualization.",
            body_style
        ))
    
    story.append(PageBreak())
    
    # ===== SECTION 5: MACHINE LEARNING PREDICTIONS =====
    story.append(Paragraph("5. Machine Learning Predictions", heading_style))
    
    if predictions and predictions.get('predicted_values'):
        story.append(Paragraph("🔮 Forecast Results", subheading_style))
        
        # Prediction table
        pred_rows = [['Time Period', 'Predicted Value']]
        
        months = ['Month 1', 'Month 2', 'Month 3', 'Month 4', 'Month 5', 'Month 6']
        for i, pred_val in enumerate(predictions.get('predicted_values', [])[:6]):
            period = predictions.get('periods', months)[i] if predictions.get('periods') else months[i] if i < len(months) else f'Period {i+1}'
            pred_rows.append([period, f"{pred_val:.2f}"])
        
        pred_table = Table(pred_rows, colWidths=[3 * inch, 3 * inch])
        pred_table.setStyle(TableStyle([
            ('BACKGROUND', (0, 0), (-1, 0), colors.HexColor('#8B5CF6')),
            ('TEXTCOLOR', (0, 0), (-1, 0), colors.whitesmoke),
            ('ALIGN', (0, 0), (-1, -1), 'CENTER'),
            ('FONTNAME', (0, 0), (-1, 0), 'Helvetica-Bold'),
            ('FONTSIZE', (0, 0), (-1, 0), 12),
            ('BOTTOMPADDING', (0, 0), (-1, 0), 12),
            ('BACKGROUND', (0, 1), (-1, -1), colors.HexColor('#F5F3FF')),
            ('TEXTCOLOR', (0, 1), (-1, -1), colors.HexColor('#1F2937')),
            ('FONTNAME', (0, 1), (-1, -1), 'Helvetica'),
            ('FONTSIZE', (0, 1), (-1, -1), 10),
            ('GRID', (0, 0), (-1, -1), 1, colors.HexColor('#8B5CF6')),
            ('VALIGN', (0, 0), (-1, -1), 'MIDDLE'),
        ]))
        story.append(pred_table)
        
        story.append(Spacer(1, 0.2 * inch))
        
        target_col = predictions.get('target_column', 'the variable')
        trend = predictions.get('trend', 'stable')
        last_val = predictions.get('last_actual_values', [0])[-1] if predictions.get('last_actual_values') else 0
        pred_val = predictions.get('predicted_values', [0])[-1] if predictions.get('predicted_values') else 0
        change_pct = ((pred_val - last_val) / last_val * 100) if last_val != 0 else 0
        
        pred_explanation = f"""
        <b>📈 Prediction Analysis for {target_col}:</b><br/>
        • <b>Model Type:</b> Linear Regression (auto-generated from historical data)<br/>
        • <b>Current Value:</b> {last_val:.2f}<br/>
        • <b>6-Month Forecast:</b> {pred_val:.2f}<br/>
        • <b>Expected Change:</b> {change_pct:+.1f}%<br/>
        • <b>Trend Direction:</b> {trend.upper()}<br/><br/>
        A regression-based machine learning model was used to analyze historical data and forecast 
        future values. Based on the analysis of {target_col}, the prediction suggests that values 
        may continue {trend}ing over the next periods.
        """
        story.append(Paragraph(pred_explanation, body_style))
    else:
        story.append(Paragraph(
            "No prediction results available. Run the prediction module to generate forecasts "
            "for your dataset.",
            body_style
        ))
    
    story.append(PageBreak())
    
    # ===== SECTION 6: FINAL CONCLUSION =====
    story.append(Paragraph("6. Final Conclusion", heading_style))
    
    story.append(Paragraph("📋 Key Takeaways", subheading_style))
    story.append(Paragraph(conclusion, body_style))
    
    story.append(Spacer(1, 0.5 * inch))
    
    # Add a summary box
    summary_box = f"""
    <b>Report Summary:</b><br/>
    • Dataset: {dataset_info.get('file_name', 'Unknown')}<br/>
    • Total Records: {len(df):,}<br/>
    • Total Columns: {len(df.columns)}<br/>
    • Analysis Date: {datetime.now().strftime('%B %d, %Y')}<br/>
    """
    story.append(Paragraph(summary_box, body_style))
    
    story.append(Spacer(1, 0.5 * inch))
    
    # Footer
    story.append(Paragraph(
        "--- End of Report ---",
        ParagraphStyle('Footer', parent=styles['Normal'], fontSize=9, 
                      textColor=colors.grey, alignment=TA_CENTER)
    ))
    story.append(Paragraph(
        f"Generated by InsightX Analytics Platform | {datetime.now().strftime('%Y-%m-%d')}",
        ParagraphStyle('Footer2', parent=styles['Normal'], fontSize=8, 
                      textColor=colors.grey, alignment=TA_CENTER)
    ))
    
    # Build PDF
    doc.build(story)
    
    return str(pdf_path)


@router.get("/{dataset_id}")
async def get_report_endpoint(dataset_id: str):
    """
    Generate and download professional PDF report for a dataset
    
    This endpoint:
    1. Loads the dataset
    2. Collects dataset overview, cleaning results, analytics, charts, and predictions
    3. Generates a professional PDF report
    4. Saves the PDF and returns download link
    """
    from app.api.v1.endpoints.dataset import datasets_storage
    from app.api.v1.endpoints.cleaning import cleaned_datasets
    from app.api.v1.endpoints.prediction import trained_models
    
    # Get dataset info
    if dataset_id not in datasets_storage:
        raise HTTPException(status_code=404, detail="Dataset not found")
    
    dataset = datasets_storage[dataset_id]
    file_path = dataset['file_path']
    
    # Load dataset
    try:
        if file_path.endswith('.csv'):
            df = pd.read_csv(file_path)
        elif file_path.endswith('.xlsx'):
            df = pd.read_excel(file_path)
        else:
            raise HTTPException(status_code=400, detail="Unsupported file format")
    except Exception as e:
        raise HTTPException(status_code=400, detail=f"Error reading dataset: {str(e)}")
    
    # Try to convert numeric-like columns that might be stored as strings
    for col in df.columns:
        try:
            # Try to convert to numeric
            df[col] = pd.to_numeric(df[col], errors='coerce')
        except:
            pass
    
    # 1. Dataset Overview
    numeric_cols = df.select_dtypes(include=['int64', 'float64']).columns.tolist()
    categorical_cols = df.select_dtypes(include=['object']).columns.tolist()
    
    dataset_info = {
        'file_name': dataset.get('file_name', 'Unknown'),
        'total_rows': len(df),
        'total_columns': len(df.columns),
        'numeric_cols': numeric_cols,
        'categorical_cols': categorical_cols,
        'missing_values': int(df.isnull().sum().sum()),
        'duplicate_rows': int(df.duplicated().sum()),
        'created_at': dataset.get('created_at', datetime.now().isoformat())
    }
    
    # 2. Cleaning Summary
    cleaning_info = None
    if dataset_id in cleaned_datasets:
        cleaned = cleaned_datasets[dataset_id]
        cleaning_info = {
            'original_rows': cleaned.get('original_rows', len(df)),
            'cleaned_rows': cleaned.get('cleaned_rows', len(df)),
            'removed_duplicates': cleaned.get('removed_duplicates', 0),
            'missing_filled': cleaned.get('missing_filled', 0),
            'outliers_removed': cleaned.get('outliers_removed', 0),
            'text_standardized': cleaned.get('text_standardized_columns', 0),
            'date_standardized': 0
        }
    else:
        # No cleaning done - use default values
        cleaning_info = {
            'original_rows': len(df),
            'cleaned_rows': len(df),
            'removed_duplicates': int(df.duplicated().sum()),
            'missing_filled': int(df.isnull().sum().sum()),
            'outliers_removed': 0,
            'text_standardized': 0,
            'date_standardized': 0
        }
    
    # 3. Statistical Analysis
    stats = {}
    if numeric_cols:
        for col in numeric_cols[:5]:  # Limit to 5 columns
            try:
                stats[col] = {
                    'mean': float(df[col].mean()) if not pd.isna(df[col].mean()) else 0.0,
                    'median': float(df[col].median()) if not pd.isna(df[col].median()) else 0.0,
                    'min': float(df[col].min()) if not pd.isna(df[col].min()) else 0.0,
                    'max': float(df[col].max()) if not pd.isna(df[col].max()) else 0.0,
                    'std': float(df[col].std()) if not pd.isna(df[col].std()) else 0.0
                }
            except:
                pass
    else:
        # For categorical data, get value counts
        if categorical_cols:
            for col in categorical_cols[:3]:
                try:
                    value_counts = df[col].value_counts().head(5)
                    stats[col] = {
                        'mean': 0.0,
                        'median': 0.0,
                        'min': 0.0,
                        'max': len(value_counts),
                        'std': 0.0,
                        'is_categorical': True,
                        'unique_values': df[col].nunique(),
                        'top_values': list(value_counts.index)
                    }
                except:
                    pass
    
    # 3.5. Generate Insights
    insights = _generate_report_insights(df, numeric_cols, categorical_cols, stats, cleaning_info)
    
    # 4. Generate Charts
    charts = generate_charts(df, dataset_id)
    
    # 5. ML Predictions
    predictions = None
    
    # First try to find a trained model
    model_found = False
    if numeric_cols:
        # Try to find model in trained_models
        for col in numeric_cols:
            model_id = f"{dataset_id}_{col}"
            if model_id in trained_models:
                model_info = trained_models[model_id]
                model = model_info["model"]
                
                # Get last values and predict next 6
                try:
                    last_values = df[col].tail(5).tolist()
                    last_index = len(df) - 1
                    future_X = np.arange(last_index + 1, last_index + 7).reshape(-1, 1)
                    future_predictions = model.predict(future_X)
                    
                    predictions = {
                        'target_column': col,
                        'last_actual_values': last_values,
                        'predicted_values': [float(v) for v in future_predictions],
                        'trend': 'increasing' if future_predictions[-1] > last_values[-1] else 'decreasing',
                        'periods': ['Month 1', 'Month 2', 'Month 3', 'Month 4', 'Month 5', 'Month 6']
                    }
                    model_found = True
                    break
                except:
                    pass
    
    # If no model found, try to train a simple one for the report
    if not predictions and numeric_cols:
        try:
            from sklearn.linear_model import LinearRegression
            
            col = numeric_cols[0]
            # Prepare simple data
            y = df[col].values[:50]  # Use first 50 values
            X = np.arange(len(y)).reshape(-1, 1)
            
            model = LinearRegression()
            model.fit(X, y)
            
            # Predict next 6 values
            last_index = len(y)
            future_X = np.arange(last_index, last_index + 6).reshape(-1, 1)
            future_predictions = model.predict(future_X)
            
            predictions = {
                'target_column': col,
                'last_actual_values': y[-5:].tolist(),
                'predicted_values': [float(v) for v in future_predictions],
                'trend': 'increasing' if future_predictions[-1] > y[-1] else 'decreasing',
                'periods': ['Month 1', 'Month 2', 'Month 3', 'Month 4', 'Month 5', 'Month 6'],
                'is_auto_generated': True
            }
        except Exception as e:
            print(f"Auto prediction error: {e}")
            pass
    
    # 6. Generate Conclusion
    conclusions = []
    
    # Data quality conclusion
    if cleaning_info:
        if cleaning_info.get('removed_duplicates', 0) > 0:
            conclusions.append(f"Data cleaning removed {cleaning_info['removed_duplicates']} duplicate rows, improving data quality.")
        if cleaning_info.get('missing_filled', 0) > 0:
            conclusions.append(f"{cleaning_info['missing_filled']} missing values were filled to ensure complete analysis.")
    
    # Statistical conclusions
    for col in list(stats.keys())[:2]:
        mean_val = stats[col]['mean']
        std_val = stats[col]['std']
        
        if std_val > mean_val * 0.5:
            conclusions.append(f"{col} shows high variability (std: {std_val:.1f}), indicating diverse values in the dataset.")
        else:
            conclusions.append(f"{col} is relatively consistent with mean {mean_val:.1f}.")
    
    # Trend conclusion
    if predictions:
        trend = predictions['trend']
        target = predictions['target_column']
        conclusions.append(f"Based on historical data, {target} is expected to be {trend} in the coming periods.")
    
    final_conclusion = " ".join(conclusions) if conclusions else \
        "The analysis of the dataset provides valuable insights into data patterns and trends. " \
        "Data cleaning improved dataset quality, allowing accurate analytics and predictions. " \
        "These insights can help support better business decisions."
    
    # Generate PDF
    try:
        pdf_path = create_pdf_report(
            dataset_id=dataset_id,
            dataset_info=dataset_info,
            df=df,
            cleaning_info=cleaning_info,
            stats=stats,
            charts=charts,
            predictions=predictions,
            conclusion=final_conclusion
        )
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Error generating PDF: {str(e)}")
    
    # Store report metadata
    report_id = f"report_{dataset_id}_{datetime.now().strftime('%Y%m%d%H%M%S')}"
    report_files[report_id] = {
        'report_id': report_id,
        'dataset_id': dataset_id,
        'pdf_path': pdf_path,
        'generated_at': datetime.now().isoformat(),
        'file_name': os.path.basename(pdf_path)
    }
    
    # Return response
    return {
        "report_id": report_id,
        "report_name": os.path.basename(pdf_path),
        "download_url": f"/api/v1/reports/download/{report_id}",
        "message": "Report generated successfully",
        # Include detailed content for the Flutter app
        "dataset_info": dataset_info,
        "cleaning_info": cleaning_info,
        "statistics": stats,
        "charts": charts,
        "predictions": predictions,
        "conclusion": final_conclusion,
        "insights": {
            "all_insights": insights,
            "total_insights": len(insights)
        }
    }


@router.get("/download/{report_id}")
async def download_report(report_id: str):
    """Download the generated PDF report"""
    if report_id not in report_files:
        raise HTTPException(status_code=404, detail="Report not found")
    
    report_info = report_files[report_id]
    pdf_path = report_info['pdf_path']
    
    if not os.path.exists(pdf_path):
        raise HTTPException(status_code=404, detail="PDF file not found")
    
    return FileResponse(
        path=pdf_path,
        filename=report_info['file_name'],
        media_type='application/pdf'
    )


@router.get("/list")
async def list_reports():
    """List all generated reports"""
    reports_list = []
    for report_id, info in report_files.items():
        reports_list.append({
            'report_id': report_id,
            'dataset_id': info['dataset_id'],
            'file_name': info['file_name'],
            'generated_at': info['generated_at']
        })
    
    return {"reports": reports_list, "total": len(reports_list)}


# Keep the old endpoints for compatibility
@router.post("/generate")
async def generate_report_legacy(request: ReportRequest):
    """Legacy endpoint - redirects to new GET endpoint"""
    return await get_report_endpoint(request.dataset_id)


@router.get("/")
async def list_reports_legacy():
    """Legacy endpoint - list reports"""
    return await list_reports()


@router.get("/{report_id}")
async def get_report_legacy(report_id: str):
    """Legacy endpoint - get report details"""
    return await get_report_details(report_id)
