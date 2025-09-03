FROM ruby:3.2-slim

# Build deps for native gems + OpenSSL headers
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential git curl ca-certificates pkg-config \
    libssl-dev libffi-dev \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Install gems first for layer caching
COPY Gemfile* ./
RUN bundle config set --local path 'vendor/bundle' \
 && bundle install

# App code
COPY . .
RUN chmod +x bitcoin_wallet.rb

CMD ["bundle", "exec", "ruby", "bitcoin_wallet.rb"]
