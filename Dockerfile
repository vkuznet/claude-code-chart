FROM golang:1.24-bookworm

ENV DEBIAN_FRONTEND=noninteractive

# Install system dependencies + Python 3 language support
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates curl git vim bash sudo zstd links2 \
    python3 python3-pip python3-venv \
    && rm -rf /var/lib/apt/lists/*

# Install kubectl (dynamically detects amd64 or arm64 architecture)
RUN ARCH=$(dpkg --print-architecture) \
    && curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/${ARCH}/kubectl" \
    && chmod +x kubectl \
    && mv kubectl /usr/local/bin/kubectl

# Install helm (official installer script handles architecture detection)
RUN curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 \
    && chmod +x get_helm.sh \
    && ./get_helm.sh \
    && rm get_helm.sh

# Pull the official pre-compiled production Bifrost binary from /app/main
COPY --from=maximhq/bifrost:latest /app/main /usr/local/bin/bifrost
RUN chmod +x /usr/local/bin/bifrost

# install ollama
RUN curl -fsSL https://ollama.com/install.sh -o /tmp/install.sh \
    && chmod +x /tmp/install.sh \
    && /tmp/install.sh \
    && rm /tmp/install.sh

# install openclaw
#RUN curl -fsSL https://openclaw.ai/install.sh -o /tmp/install.sh \
#    && chmod +x /tmp/install.sh \
#    && /tmp/install.sh --no-onboard \
#    && rm /tmp/install.sh

# Create non-root user with sudo access
RUN useradd -m -u 1000 appuser \
    && usermod -aG sudo appuser \
    && echo "appuser ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

USER appuser
WORKDIR /home/appuser

# Install Claude CLI (as non-root user)
RUN curl -fsSL https://claude.ai/install.sh -o /tmp/install.sh \
    && chmod +x /tmp/install.sh \
    && /tmp/install.sh \
    && rm /tmp/install.sh

# Ensure user-local bin and Go binaries are in PATH
ENV PATH="/home/appuser/.local/bin:/go/bin:${PATH}"

# Ollama storage
ENV OLLAMA_HOST=0.0.0.0:11434
ENV OLLAMA_MODELS=/home/appuser/.ollama/models

# Copy entrypoint
COPY --chown=appuser:appuser entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Expose Ollama port (11434) and Bifrost's default UI/Proxy port (8080)
EXPOSE 11434 8080

ENTRYPOINT ["/entrypoint.sh"]
