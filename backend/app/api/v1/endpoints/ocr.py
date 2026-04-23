"""
ENTERPRISE OCR SERVICE
Image + PDF + Invoice Parser + Table Extraction
"""

from fastapi import APIRouter, UploadFile, File
from pydantic import BaseModel
import pytesseract
import easyocr
import cv2
import numpy as np
from PIL import Image
import io
import re
import time
from pdf2image import convert_from_bytes

router = APIRouter()

# Windows only (if needed)
# pytesseract.pytesseract.tesseract_cmd = r"C:\Program Files\Tesseract-OCR\tesseract.exe"

reader = easyocr.Reader(['en'], gpu=False)


# ==============================
# UTILITY FUNCTIONS
# ==============================

def preprocess_image(image_np):
    gray = cv2.cvtColor(image_np, cv2.COLOR_BGR2GRAY)
    blur = cv2.GaussianBlur(gray, (5, 5), 0)
    _, thresh = cv2.threshold(blur, 150, 255, cv2.THRESH_BINARY)
    return thresh


def extract_invoice_fields(text):
    invoice_data = {}

    date_match = re.search(r'\d{4}-\d{2}-\d{2}', text)
    amount_match = re.search(r'\$?\d+(?:,\d{3})*(?:\.\d{2})?', text)
    invoice_no_match = re.search(r'INV[-\d]+', text)

    invoice_data["date"] = date_match.group() if date_match else None
    invoice_data["invoice_number"] = invoice_no_match.group() if invoice_no_match else None
    invoice_data["total_amount"] = amount_match.group() if amount_match else None

    return invoice_data


def extract_table_from_text(text):
    lines = text.split("\n")
    table = []

    for line in lines:
        if line.strip():
            row = re.split(r'\s{2,}|\t', line.strip())
            if len(row) > 1:
                table.append(row)

    return table


def calculate_confidence(data):
    confidences = [int(conf) for conf in data["conf"] if conf != '-1']
    return round(sum(confidences) / len(confidences) / 100, 2) if confidences else 0


# ==============================
# MAIN OCR ENDPOINT
# ==============================

@router.post("/ocr/full")
async def full_ocr(file: UploadFile = File(...)):

    start_time = time.time()
    content = await file.read()

    text = ""

    # Detect PDF or Image
    if file.filename.endswith(".pdf"):
        pages = convert_from_bytes(content)
        for page in pages:
            image_np = np.array(page)
            processed = preprocess_image(image_np)
            text += pytesseract.image_to_string(processed)
    else:
        image = Image.open(io.BytesIO(content))
        image_np = np.array(image)
        processed = preprocess_image(image_np)

        # Hybrid OCR (EasyOCR + Tesseract)
        easy_text = reader.readtext(processed, detail=0)
        tess_text = pytesseract.image_to_string(processed)

        text = "\n".join(easy_text) + "\n" + tess_text

    # Word count
    words_count = len(text.split())

    # Invoice structured extraction
    invoice_data = extract_invoice_fields(text)

    # Table extraction
    table_data = extract_table_from_text(text)

    # Confidence using Tesseract
    data = pytesseract.image_to_data(processed, output_type=pytesseract.Output.DICT)
    confidence = calculate_confidence(data)

    processing_time = round(time.time() - start_time, 2)

    return {
        "raw_text": text.strip(),
        "words_count": words_count,
        "confidence": confidence,
        "invoice_data": invoice_data,
        "detected_tables": table_data,
        "processing_time": f"{processing_time}s",
        "status": "success"
    }
