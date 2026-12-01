"""AWS Lambda entry point (API Gateway HTTP API / Function URL).

Deploy: backend/ folder ka zip -> handler `lambda_handler.handler`.
Environment: DATABASE_URL (Postgres), RGT_ADMIN_PASS, WHATSAPP_TOKEN (optional).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from mangum import Mangum  # noqa: E402

from main import app  # noqa: E402

# lifespan="off" -> Lambda par startup/shutdown events skip (cold start fast)
handler = Mangum(app, lifespan="off")
