# Bitcoin Wallet

A simple, self-contained Bitcoin wallet written in Ruby that operates on the **Signet testnet**. This wallet provides both command-line and interactive menu interfaces for Bitcoin operations.

## 🚀 Features

- **Single-address wallet** using P2WPKH (Pay-to-Witness-Public-Key-Hash) addresses
- **Interactive menu system** with user-friendly prompts
- **Command-line interface** for automation and scripting
- **Native SegWit transactions** with proper BIP143 sighashing
- **Automatic change management** with dust limit protection
- **Fixed fee structure** (1,000 sats per transaction)
- **Real-time balance checking** via mempool.space API
- **UTXO management** and transaction building
- **Docker support** for easy deployment

## 🏗️ Architecture

- **Language**: Ruby 3.3.8+
- **Bitcoin Library**: bitcoinrb gem (~> 1.9)
- **Network**: Bitcoin Signet (development testnet)
- **Address Type**: P2WPKH (Bech32)
- **Transaction Type**: Native SegWit
- **API**: mempool.space Signet REST API
- **Storage**: JSON-based wallet persistence

## 📋 Prerequisites

- **Docker** installed and running
- **Ruby 3.3.8+** (if running locally without Docker)
- **Internet connection** for API access

## 🐳 Quick Start with Docker

### 1. Build the Docker Image
```bash
sudo docker build -t bitcoin-wallet .
```

### 2. Run Interactive Menu
```bash
sudo docker run -it --rm -v $(pwd)/data:/app/data bitcoin-wallet
```

### 3. Run Quick Commands
```bash
# Show wallet address
sudo docker run --rm -v $(pwd)/data:/app/data bitcoin-wallet address

# Check balance
sudo docker run --rm -v $(pwd)/data:/app/data bitcoin-wallet balance

# List UTXOs
sudo docker run --rm -v $(pwd)/data:/app/data bitcoin-wallet utxos

# Send Bitcoin
sudo docker run --rm -v $(pwd)/data:/app/data bitcoin-wallet send <address> <amount>
```

## 🚀 Using Docker Compose

### Interactive Menu
```bash
sudo docker-compose run --rm bitcoin-wallet
```

### Quick Commands
```bash
sudo docker-compose run --rm bitcoin-wallet address
sudo docker-compose run --rm bitcoin-wallet balance
sudo docker-compose run --rm bitcoin-wallet utxos
sudo docker-compose run --rm bitcoin-wallet send <address> <amount>
```

## 💻 Local Development

### 1. Install Dependencies
```bash
bundle install
```

### 2. Run the Wallet
```bash
# Interactive menu
ruby wallet.rb

# Quick commands
ruby wallet.rb address
ruby wallet.rb balance
ruby wallet.rb utxos
ruby wallet.rb send <address> <amount>
```

## 📖 Usage Guide

### Interactive Menu Options

1. **Initialize/Create Wallet** - Generate new wallet or show existing
2. **Show Wallet Address** - Display current wallet address
3. **Check Balance** - Show confirmed + unconfirmed balances
4. **List UTXOs** - Display spendable transaction outputs
5. **Send Bitcoin** - Interactive Bitcoin sending with validation
6. **Exit** - Clean exit from the application

### Command Line Usage

```bash
# Initialize wallet
ruby wallet.rb init

# Show wallet address
ruby wallet.rb address

# Check balance
ruby wallet.rb balance

# List UTXOs
ruby wallet.rb utxos

# Send Bitcoin
ruby wallet.rb send <destination_address> <amount_in_btc>
```

### Examples

```bash
# Send 0.001 BTC to an address
ruby wallet.rb send tb1qxxx... 0.001

# Check current balance
ruby wallet.rb balance

# Show wallet address
ruby wallet.rb address
```

## 🔧 Configuration

### Environment Variables
- **Network**: Automatically set to Signet testnet
- **API Base**: `https://mempool.space/signet/api`
- **Fixed Fee**: 1,000 sats (0.00001 sBTC)
- **Dust Limit**: 546 sats

### Data Storage
- **Wallet File**: `./data/wallet.json`
- **Private Key**: Stored as WIF format
- **Address**: P2WPKH Bech32 format

## 🛡️ Security Features

- **SegWit transactions** with BIP143 sighashing
- **Input validation** before transaction building
- **Signature verification** for all inputs
- **Dust protection** for change outputs
- **Local key storage** (never transmitted)

## 🌐 Network Information

- **Network**: Bitcoin Signet (testnet)
- **Purpose**: Development and testing
- **Block Explorer**: [mempool.space/signet](https://mempool.space/signet)
- **Faucet**: Available for testnet Bitcoin

## 📁 Project Structure

```
bitcoin_wallet/
├── wallet.rb          # Main wallet application
├── Gemfile            # Ruby dependencies
├── Dockerfile         # Docker configuration
├── docker-compose.yml # Docker Compose setup
├── .dockerignore      # Docker build exclusions
├── data/              # Wallet data directory
│   └── wallet.json    # Wallet configuration
└── README.md          # This file
```

## 🔍 API Endpoints

The wallet uses the following mempool.space Signet API endpoints:

- `GET /address/:addr` - Address information and statistics
- `GET /address/:addr/utxo` - Unspent transaction outputs
- `POST /tx` - Broadcast raw transaction

## 🚨 Important Notes

1. **Testnet Only**: This wallet operates on Bitcoin Signet testnet
2. **No Real Money**: All transactions use testnet Bitcoin (sBTC)
3. **Data Persistence**: Wallet data is stored in `./data/` directory
4. **Private Keys**: Keep your `wallet.json` file secure
5. **Network Access**: Requires internet connection for API calls

## 🐛 Troubleshooting

### Common Issues

1. **Permission Denied**: Use `sudo` for Docker commands
2. **Build Failures**: Ensure Docker is running and has sufficient resources
3. **API Errors**: Check internet connection and mempool.space availability
4. **Balance Issues**: Verify you're on Signet testnet

### Debug Commands

```bash
# Check Docker status
sudo docker ps

# View container logs
sudo docker logs <container_id>

# Interactive shell in container
sudo docker run -it --rm -v $(pwd)/data:/app/data bitcoin-wallet bash
```

## 🤝 Contributing

This is a simple, focused Bitcoin wallet implementation. Feel free to:

- Report bugs or issues
- Suggest improvements
- Fork and modify for your needs
- Add new features while maintaining simplicity

## 📄 License

This project is open source. Use at your own risk for educational and development purposes.

## ⚠️ Disclaimer

This wallet is for **development and testing purposes only**. It operates on Bitcoin Signet testnet and should not be used for real Bitcoin transactions. Always verify and test thoroughly before using with real funds.

---

**Happy Bitcoin Development! 🚀**
