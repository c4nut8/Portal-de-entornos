FROM codercom/code-server:latest
USER root
RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 python3-pip python3-venv default-jdk-headless nodejs npm \
    build-essential git curl && rm -rf /var/lib/apt/lists/*
USER coder
RUN code-server --install-extension ms-python.python || true
WORKDIR /home/coder/project
