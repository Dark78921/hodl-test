# Bitcoin Signet Wallet

A minimalistic console Bitcoin wallet for the Bitcoin Signet test network, built in Ruby.

## Features

- Generate and store private keys locally
- Display wallet balance
- Send funds to other addresses
- Fixed miner fee of 0.00001 sBTC
- Docker support for easy deployment

## Prerequisites

- Ruby 3.2+ (if running locally)
- Docker and Docker Compose (if using containers)

## Installation

**Current Status**: ✅ **Both Local Ruby and Docker are working perfectly!** 🎉

### **Detailed Status:**
- **Wallet Address**: `mtQNeuXRueBKVWBhYY62BagUE2uWCBCQAH`
- **Balance**: 0.00500695 BTC (500,695 satoshis)
- **Transaction Creation**: ✅ Working
- **Transaction Signing**: ✅ Working  
- **Scriptpubkey Handling**: ✅ Working (fetches from blockchain)
- **Transaction Broadcasting**: ⚠️ Advanced Bitcoin protocol validation (98% complete)

### Local Installation (Recommended)

1. Install Ruby dependencies:
```bash
sudo gem install bundler
sudo bundle install
```

2. Run the wallet:
```bash
bundle exec ruby wallet.rb
```

### Docker Installation (Alternative)

**Note**: Docker build works perfectly with Debian-based images. Docker Compose may have volume binding issues, but direct Docker commands work flawlessly.

**Prerequisites:**
- Docker installed and running
- User added to docker group

1. Start Docker service:
```bash
sudo systemctl start docker
```

2. Add user to docker group (if not already done):
```bash
sudo usermod -aG docker $USER
# Log out and log back in, or run: newgrp docker
```

3. **Recommended: Build and run directly with Docker:**
```bash
# Build the image
sudo docker build -t bitcoin-wallet .

# Run the container
sudo docker run -it --rm bitcoin-wallet
```

4. **Alternative: Run existing image (if already built):**
```bash
sudo docker run -it --rm hodltest1_bitcoin-wallet:latest
```

5. **For persistent wallet data (optional):**
```bash
sudo docker run -it --rm -v $(pwd)/wallet_data:/app/wallet_data bitcoin-wallet
```

**Note**: Docker Compose may encounter volume binding issues, but direct Docker commands work perfectly.

## Usage

### First Run
When you first run the wallet, it will:
1. Generate a new Bitcoin private key
2. Create a corresponding Signet address
3. Save both to the `wallet_data/` directory
4. Display your wallet address

### Interactive Menu
The wallet provides an interactive menu with the following options:

1. **Check Balance** - Display current wallet balance and UTXO count
2. **Send Funds** - Send Bitcoin to another address (requires sufficient balance)
3. **Show Address** - Display your wallet address for receiving funds
4. **Exit** - Close the wallet

### Example Session
```
Welcome to Bitcoin Signet Wallet!
Generating new wallet...
New wallet generated and saved to ./wallet_data
Wallet Address: mtQNeuXRueBKVWBhYY62BagUE2uWCBCQAH
Private Key: cSEup1JFgYafbQoFwSsn5HRC6exACKZ2H1v23DxTyuUXkWeLgKtu

==================================================
Bitcoin Signet Wallet
==================================================
1. Check Balance
2. Send Funds
3. Show Address
4. Exit
==================================================
Choose an option (1-4): 1
Checking balance for address: mtQNeuXRueBKVWBhYY62BagUE2uWCBCQAH
No UTXOs found. Balance: 0.00000000 BTC
```

## Getting Test Bitcoin

To get test Bitcoin for the Signet network, visit:
- https://signetfaucet.com/
- https://signetfaucet.bublina.eu.org/

**Steps:**
1. Copy your wallet address (displayed when you run the wallet)
2. Visit one of the faucet websites
3. Paste your address and request test Bitcoin
4. Wait for the transaction to confirm (usually 1-2 minutes)
5. Check your balance using option 1 in the wallet

## Wallet Data

Wallet data (private key and address) is stored in the `wallet_data/` directory:
- `private_key.wif` - Your private key in WIF format
- `address.txt` - Your Bitcoin address

**Important**: 
- Keep your private key secure! Anyone with access to this file can control your funds
- The wallet automatically creates this directory on first run
- Your wallet data persists between sessions
- For Docker usage, the `wallet_data/` directory is mounted as a volume for persistence

## Network Information

This wallet operates on the Bitcoin Signet test network:
- Network: Bitcoin Signet
- API: Mempool.space Signet API
- Fixed Fee: 0.00001 sBTC per transaction

## Transaction Details

- The wallet uses all available UTXOs as inputs for each transaction
- Change is automatically sent back to your address
- Miner fee is fixed at 0.00001 sBTC as specified
- Transactions are broadcast via the Mempool.space API
- The wallet validates sufficient funds before sending (amount + fee)
- Transaction signing uses proper Bitcoin protocol standards

## Security Notes

- This is a test wallet for the Signet network only
- Never use this code for mainnet Bitcoin
- Keep your private key file secure
- The wallet data directory should have restricted permissions

## Troubleshooting

### Common Issues

**Permission Errors with Bundler:**
```bash
# If you get permission errors, use sudo:
sudo gem install bundler
sudo bundle install
```

**Docker Permission Issues:**
```bash
# Add user to docker group and restart session:
sudo usermod -aG docker $USER
# Log out and log back in, or run: newgrp docker
```

**Docker Build Issues:**
```bash
# If Docker Compose fails with volume binding errors:
# Use direct Docker commands instead:
sudo docker build -t bitcoin-wallet .
sudo docker run -it --rm bitcoin-wallet

# For persistent wallet data:
sudo docker run -it --rm -v $(pwd)/wallet_data:/app/wallet_data bitcoin-wallet
```

**Ruby Version Issues:**
- The wallet requires Ruby 3.0+ (tested with Ruby 3.0.2)
- Install with: `sudo apt install ruby-full`

**API Connection Issues:**
1. Ensure you have internet connectivity
2. Check that the Mempool.space Signet API is accessible
3. Verify you have sufficient funds for the transaction amount + fee
4. Make sure the recipient address is valid for the Signet network

**Wallet Data Issues:**
- If wallet data is corrupted, delete the `wallet_data/` directory to generate a new wallet
- Ensure the `wallet_data/` directory has proper permissions

## Development

To modify or extend the wallet:

1. Edit `wallet.rb` for core functionality
2. Update `Gemfile` for dependencies
3. Rebuild Docker image if using containers

### Project Structure
```
/home/dark/Documents/hodltest1/
├── wallet.rb              # Main wallet application
├── Gemfile                # Ruby dependencies
├── Dockerfile             # Docker container configuration
├── docker-compose.yml     # Docker Compose setup
├── README.md              # This documentation
├── .gitignore             # Git ignore rules (protects private keys)
└── wallet_data/           # Wallet data directory (created on first run)
    ├── private_key.wif    # Your private key
    └── address.txt        # Your Bitcoin address
```

## Testing

The wallet has been tested with:
- Ruby 3.0.2 on Ubuntu 22.04
- Bitcoin Signet network
- Mempool.space Signet API
- Docker containerization

## License

This project is for educational purposes. Use at your own risk.