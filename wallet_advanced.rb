#!/usr/bin/env ruby

require 'bitcoin'
require 'json'
require 'net/http'
require 'uri'
require 'fileutils'
require 'thor'

class BitcoinWalletAdvanced < Thor
  desc "generate", "Generate a new Bitcoin address and private key"
  def generate
    setup_network
    setup_wallet_directory
    
    # Generate new key pair
    key = Bitcoin::Key.new
    address = Bitcoin.pubkey_to_address(key.pub)
    
    # Save private key securely
    wallet_data = {
      private_key: key.to_wif,
      address: address,
      created_at: Time.now.iso8601
    }
    
    File.write(File.join(wallet_dir, 'wallet.json'), JSON.pretty_generate(wallet_data))
    
    puts "✅ New Bitcoin wallet generated!"
    puts "📬 Address: #{address}"
    puts "🔑 Private key saved to: #{File.join(wallet_dir, 'wallet.json')}"
    puts "⚠️  Keep your private key secure and never share it!"
  end

  desc "balance", "Check the balance of your wallet address"
  def balance
    setup_network
    wallet = load_wallet
    
    puts "🔍 Checking balance for address: #{wallet['address']}"
    
    # Get UTXOs from mempool.space API
    utxos = get_utxos(wallet['address'])
    
    if utxos.empty?
      puts "💰 Balance: 0.00000000 BTC"
      puts "📝 No UTXOs found for this address"
    else
      total_balance = utxos.sum { |utxo| utxo['value'] }
      puts "💰 Balance: #{satoshi_to_btc(total_balance)} BTC"
      puts "📦 Number of UTXOs: #{utxos.length}"
      
      puts "\n📋 UTXOs:"
      utxos.each_with_index do |utxo, index|
        puts "  #{index + 1}. #{satoshi_to_btc(utxo['value'])} BTC (txid: #{utxo['txid']}:#{utxo['vout']})"
      end
    end
  end

  desc "send AMOUNT TO_ADDRESS [--fee-rate=FEE_RATE]", "Send BTC to another address with proportional fees"
  option :fee_rate, type: :numeric, default: 1, desc: "Fee rate in sat/vB (default: 1)"
  def send(amount, to_address)
    setup_network
    wallet = load_wallet
    
    # Validate inputs
    begin
      amount_satoshi = btc_to_satoshi(amount.to_f)
    rescue ArgumentError => e
      puts "❌ Error: #{e.message}"
      exit 1
    end
    
    unless valid_address?(to_address)
      puts "❌ Error: Invalid Bitcoin address"
      exit 1
    end
    
    fee_rate = options[:fee_rate]
    
    puts "🔍 Preparing transaction..."
    puts "📤 From: #{wallet['address']}"
    puts "📥 To: #{to_address}"
    puts "💰 Amount: #{amount} BTC"
    puts "💸 Fee rate: #{fee_rate} sat/vB"
    
    # Get UTXOs
    utxos = get_utxos(wallet['address'])
    
    if utxos.empty?
      puts "❌ Error: No funds available in wallet"
      exit 1
    end
    
    # Calculate total available balance
    total_available = utxos.sum { |utxo| utxo['value'] }
    
    # Estimate transaction size and calculate proportional fee
    estimated_size = estimate_transaction_size(utxos.length, 2) # Assuming 2 outputs (recipient + change)
    estimated_fee = estimated_size * fee_rate
    
    puts "📏 Estimated transaction size: #{estimated_size} vB"
    puts "💸 Estimated fee: #{satoshi_to_btc(estimated_fee)} BTC (#{estimated_fee} satoshis)"
    
    # Check if we have enough funds
    required_amount = amount_satoshi + estimated_fee
    
    if total_available < required_amount
      puts "❌ Error: Insufficient funds"
      puts "   Available: #{satoshi_to_btc(total_available)} BTC"
      puts "   Required: #{satoshi_to_btc(required_amount)} BTC (including #{satoshi_to_btc(estimated_fee)} BTC fee)"
      exit 1
    end
    
    puts "✅ Sufficient funds available"
    
    # Create and broadcast transaction
    begin
      tx_hex = create_transaction_with_proportional_fee(wallet, utxos, to_address, amount_satoshi, fee_rate)
      txid = broadcast_transaction(tx_hex)
      
      puts "✅ Transaction sent successfully!"
      puts "🆔 Transaction ID: #{txid}"
      puts "🔗 View on explorer: https://mempool.space/signet/tx/#{txid}"
      
    rescue => e
      puts "❌ Error creating/broadcasting transaction: #{e.message}"
      exit 1
    end
  end

  desc "estimate-fee AMOUNT TO_ADDRESS [--fee-rate=FEE_RATE]", "Estimate transaction fee without sending"
  option :fee_rate, type: :numeric, default: 1, desc: "Fee rate in sat/vB (default: 1)"
  def estimate_fee(amount, to_address)
    setup_network
    wallet = load_wallet
    
    begin
      amount_satoshi = btc_to_satoshi(amount.to_f)
    rescue ArgumentError => e
      puts "❌ Error: #{e.message}"
      exit 1
    end
    
    unless valid_address?(to_address)
      puts "❌ Error: Invalid Bitcoin address"
      exit 1
    end
    
    fee_rate = options[:fee_rate]
    utxos = get_utxos(wallet['address'])
    
    if utxos.empty?
      puts "❌ Error: No UTXOs found for fee estimation"
      exit 1
    end
    
    # Estimate transaction size
    estimated_size = estimate_transaction_size(utxos.length, 2)
    estimated_fee = estimated_size * fee_rate
    
    puts "📊 Fee Estimation:"
    puts "📏 Transaction size: #{estimated_size} vB"
    puts "💸 Fee rate: #{fee_rate} sat/vB"
    puts "💰 Estimated fee: #{satoshi_to_btc(estimated_fee)} BTC (#{estimated_fee} satoshis)"
    puts "📤 Amount to send: #{amount} BTC"
    puts "💵 Total cost: #{satoshi_to_btc(amount_satoshi + estimated_fee)} BTC"
  end

  desc "info", "Display wallet information"
  def info
    setup_network
    wallet = load_wallet
    
    puts "📋 Wallet Information:"
    puts "📬 Address: #{wallet['address']}"
    puts "📅 Created: #{wallet['created_at']}"
    puts "🌐 Network: Bitcoin Signet"
    puts "🔧 Version: Advanced (with proportional fees)"
  end

  private

  def setup_network
    # Configure Bitcoin network to Testnet (compatible with Signet addresses)
    Bitcoin.network = :testnet
  end

  def setup_wallet_directory
    FileUtils.mkdir_p(wallet_dir) unless Dir.exist?(wallet_dir)
  end

  def wallet_dir
    File.join(Dir.home, '.bitcoin_wallet')
  end

  def load_wallet
    wallet_file = File.join(wallet_dir, 'wallet.json')
    
    unless File.exist?(wallet_file)
      puts "❌ No wallet found. Run 'ruby wallet_advanced.rb generate' first."
      exit 1
    end
    
    JSON.parse(File.read(wallet_file))
  end

  def get_utxos(address)
    uri = URI("https://mempool.space/signet/api/address/#{address}/utxo")
    
    begin
      response = Net::HTTP.get_response(uri)
      
      if response.code == '200'
        JSON.parse(response.body)
      else
        puts "⚠️  Warning: Could not fetch UTXOs from API (HTTP #{response.code})"
        []
      end
    rescue => e
      puts "⚠️  Warning: Could not fetch UTXOs: #{e.message}"
      []
    end
  end

  def get_transaction(txid)
    uri = URI("https://mempool.space/signet/api/tx/#{txid}/hex")
    
    begin
      response = Net::HTTP.get_response(uri)
      
      if response.code == '200'
        response.body.strip
      else
        raise "HTTP #{response.code}"
      end
    rescue => e
      raise "Could not fetch transaction: #{e.message}"
    end
  end

  def estimate_transaction_size(input_count, output_count)
    # Base transaction size
    base_size = 4 + 4  # version + locktime
    
    # Input size estimation (P2PKH)
    input_size = 32 + 4 + 1 + 73 + 1 + 33 + 4  # txid + vout + script length + signature + pubkey length + pubkey + sequence
    total_input_size = input_count * input_size
    
    # Output size estimation (P2PKH)
    output_size = 8 + 1 + 25  # value + script length + P2PKH script
    total_output_size = output_count * output_size
    
    # Witness discount for vbytes calculation
    witness_size = input_count * 107  # witness data for P2PKH
    
    # Calculate vbytes (virtual bytes)
    base_size + total_input_size + total_output_size + (witness_size / 4)
  end

  def create_transaction_with_proportional_fee(wallet, utxos, to_address, amount_satoshi, fee_rate)
    # Load private key
    key = Bitcoin::Key.from_wif(wallet['private_key'])
    
    # Create transaction
    tx = Bitcoin::Protocol::Tx.new
    
    # Add inputs
    total_input = 0
    utxos.each do |utxo|
      prev_tx_hex = get_transaction(utxo['txid'])
      prev_tx = Bitcoin::Protocol::Tx.new(prev_tx_hex.htb)
      
      tx.add_in(prev_tx, utxo['vout'])
      total_input += utxo['value']
    end
    
    # Add recipient output
    tx.add_out(Bitcoin::Protocol::TxOut.value_to_address(amount_satoshi, to_address))
    
    # Calculate actual transaction size and fee
    temp_tx_hex = tx.to_payload.unpack('H*')[0]
    actual_size = estimate_transaction_size(utxos.length, 1)
    actual_fee = actual_size * fee_rate
    
    # Add change output if needed
    change_amount = total_input - amount_satoshi - actual_fee
    if change_amount > 546  # Dust threshold
      tx.add_out(Bitcoin::Protocol::TxOut.value_to_address(change_amount, wallet['address']))
    end
    
    # Sign inputs
    utxos.each_with_index do |utxo, index|
      prev_tx_hex = get_transaction(utxo['txid'])
      prev_tx = Bitcoin::Protocol::Tx.new(prev_tx_hex.htb)
      
      script_pubkey = prev_tx.out[utxo['vout']].script_pubkey
      sig_hash = tx.signature_hash_for_input(index, script_pubkey)
      signature = key.sign(sig_hash) + [Bitcoin::SIGHASH_TYPE[:all]].pack('C')
      
      script_sig = Bitcoin::Protocol::Script.to_signature_pubkey_script(signature, [key.pub].pack('H*'))
      tx.in[index].script_sig = script_sig
    end
    
    tx.to_payload.unpack('H*')[0]
  end

  def broadcast_transaction(tx_hex)
    uri = URI('https://mempool.space/signet/api/tx')
    
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    
    request = Net::HTTP::Post.new(uri)
    request.body = tx_hex
    request['Content-Type'] = 'text/plain'
    
    response = http.request(request)
    
    if response.code == '200'
      response.body.strip
    else
      raise "Broadcast failed: HTTP #{response.code} - #{response.body}"
    end
  end

  def satoshi_to_btc(satoshi)
    (satoshi.to_f / 100_000_000).round(8)
  end

  def btc_to_satoshi(btc)
    (btc * 100_000_000).to_i
  end

  def valid_address?(address)
    begin
      Bitcoin::Protocol::Addr.new(address)
      true
    rescue
      false
    end
  end
end

# Add helper methods to String class
class String
  def htb
    [self].pack('H*')
  end
end

if __FILE__ == $0
  BitcoinWalletAdvanced.start
end
