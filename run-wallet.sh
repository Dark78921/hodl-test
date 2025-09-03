#!/bin/bash

# Bitcoin Wallet Docker Runner Script

case "$1" in
  "build")
    echo "🔨 Building Bitcoin Wallet Docker image..."
    docker-compose build
    ;;
  "run")
    echo "🚀 Running Bitcoin Wallet (interactive menu)..."
    docker-compose run --rm bitcoin-wallet
    ;;
  "menu")
    echo "🚀 Running Bitcoin Wallet (interactive menu)..."
    docker-compose run --rm bitcoin-wallet
    ;;
  "address")
    echo "📍 Getting wallet address..."
    docker-compose run --rm bitcoin-wallet address
    ;;
  "balance")
    echo "💰 Checking wallet balance..."
    docker-compose run --rm bitcoin-wallet balance
    ;;
  "utxos")
    echo "📋 Listing UTXOs..."
    docker-compose run --rm bitcoin-wallet utxos
    ;;
  "send")
    if [ -z "$2" ] || [ -z "$3" ]; then
      echo "❌ Usage: ./run-wallet.sh send <address> <amount_btc>"
      exit 1
    fi
    echo "🚀 Sending Bitcoin..."
    docker-compose run --rm bitcoin-wallet send "$2" "$3"
    ;;
  "shell")
    echo "🐚 Opening shell in container..."
    docker-compose run --rm bitcoin-wallet bash
    ;;
  *)
    echo "Bitcoin Wallet Docker Runner"
    echo ""
    echo "Usage:"
    echo "  ./run-wallet.sh build              # Build Docker image"
    echo "  ./run-wallet.sh run                # Run interactive menu"
    echo "  ./run-wallet.sh menu               # Run interactive menu"
    echo "  ./run-wallet.sh address            # Show wallet address"
    echo "  ./run-wallet.sh balance            # Show wallet balance"
    echo "  ./run-wallet.sh utxos              # List UTXOs"
    echo "  ./run-wallet.sh send <addr> <btc> # Send Bitcoin"
    echo "  ./run-wallet.sh shell              # Open shell in container"
    echo ""
    echo "Examples:"
    echo "  ./run-wallet.sh build"
    echo "  ./run-wallet.sh run"
    echo "  ./run-wallet.sh send tb1qxxx 0.001"
    ;;
esac
