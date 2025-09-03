# Dockerfile
FROM ruby:3.3.8-slim

# Install system dependencies and build tools
RUN apt-get update && apt-get install -y \
    build-essential \
    pkg-config \
    libssl-dev \
    libffi-dev \
    bash \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Copy dependency files first for better caching
COPY Gemfile* ./
RUN bundle install

# Copy the wallet application
COPY wallet.rb ./

# Create data directory for wallet persistence
RUN mkdir -p /app/data

# Set proper permissions
RUN chmod +x wallet.rb

# Use bash for better interactive support
ENTRYPOINT ["bash", "-c", "ruby wallet.rb \"$@\"", "--"]
CMD []
