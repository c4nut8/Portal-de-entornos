FROM python:3.12-slim
WORKDIR /srv
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app app
COPY templates templates
RUN useradd -u 1000 -m portal && mkdir -p /data && chown portal /data
USER portal
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
