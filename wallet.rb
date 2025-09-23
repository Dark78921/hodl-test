#!/usr/bin/env ruby
# frozen_string_literal: true
#test comment for github

require "json"
require "net/http"
require "uri"
require "fileutils"
require "bitcoin" # from the bitcoinrb gem

# -----------------------------
# CONFIG
# -----------------------------
Bitcoin.chain_params = :signet # IMPORTANT: use Signet, not testnet. :contentReference[oaicite:1]{index=1}

DATA_DIR  = File.expand_path("./data")
WALLET_DB = File.join(DATA_DIR, "wallet.json")
API_BASE  = "https://mempool.space/signet/api" # Signet REST base. :contentReference[oaicite:2]{index=2}
FIXED_FEE_SATS = 1_000 # 0.00001 sBTC per spec
DUST_LIMIT_SATS = 546  # conservative dust check for change

FileUtils.mkdir_p(DATA_DIR)

# -----------------------------
# Simple persistence
# -----------------------------
def load_wallet
  if File.exist?(WALLET_DB)
    JSON.parse(File.read(WALLET_DB), symbolize_names: true)
  else
    {}
  end
end

def save_wallet(h)
  File.write(WALLET_DB, JSON.pretty_generate(h))
end

# -----------------------------
# Address & key
# -----------------------------
def ensure_wallet!
  w = load_wallet
  return w if w[:wif] && w[:address]

  key = Bitcoin::Key.generate
  # One-address wallet (P2WPKH Bech32 on Signet).
  addr = Bitcoin::Key.new(priv_key: key.priv_key).to_p2wpkh.addr rescue nil
  # Fallback: derive from pubkey -> p2wpkh script then to address, if needed
  addr ||= Bitcoin::Script.to_p2wpkh(key.hash160).to_addr

  wallet = { wif: key.to_wif, address: addr }
  save_wallet(wallet)
  wallet
end

def key_from_wallet
  w = ensure_wallet!
  Bitcoin::Key.from_wif(w[:wif])
end

def my_address
  ensure_wallet![:address]
end

# -----------------------------
# mempool.space Signet REST calls
# -----------------------------
def http_get(path)
  uri = URI.join(API_BASE + "/", path.sub(%r{^/}, ""))
  res = Net::HTTP.get_response(uri)
  raise "GET #{uri} => #{res.code} #{res.body}" unless res.is_a?(Net::HTTPSuccess)
  JSON.parse(res.body)
end

def http_post_raw_tx(hex)
  # POST raw tx hex as body to /api/tx
  uri = URI.join(API_BASE + "/", "tx") # /signet/api/tx per docs. :contentReference[oaicite:3]{index=3}
  req = Net::HTTP::Post.new(uri)
  req.content_type = "text/plain"
  req.body = hex
  Net::HTTP.start(uri.host, uri.port, use_ssl: true) do |http|
    res = http.request(req)
    raise "POST #{uri} => #{res.code} #{res.body}" unless res.is_a?(Net::HTTPSuccess)
    res.body # txid on success
  end
end

def address_info(addr)
  # /api/address/:addr returns chain/mempool stats. :contentReference[oaicite:4]{index=4}
  http_get("/address/#{addr}")
end

def address_utxos(addr)
  # /api/address/:addr/utxo returns spendable outputs. :contentReference[oaicite:5]{index=5}
  http_get("/address/#{addr}/utxo")
end

# -----------------------------
# Balance helpers
# -----------------------------
def sat_to_btc(s) = (s.to_i / 100_000_000.0)

def confirmed_balance_sats(addr)
  info = address_info(addr)
  info.fetch("chain_stats", {}).fetch("funded_txo_sum", 0) -
    info.fetch("chain_stats", {}).fetch("spent_txo_sum", 0)
end

def mempool_delta_sats(addr)
  info = address_info(addr)
  (info.fetch("mempool_stats", {}).fetch("funded_txo_sum", 0) -
   info.fetch("mempool_stats", {}).fetch("spent_txo_sum", 0))
end

# -----------------------------
# Build & sign a native P2WPKH tx
# -----------------------------
# We only spend our own single-address P2WPKH UTXOs.
# Key steps mirror the official bitcoinrb wiki:
# - compute sighash with sig_version: :witness_v0 and the *amount* of each input
# - push <sig><pubkey> into tx.in[i].script_witness.stack
# - verify_input_sig with amount for segwit inputs
# (See example APIs used below.) :contentReference[oaicite:6]{index=6}
def build_and_sign_p2wpkh_tx!(key:, inputs:, to_addr:, amount_sats:, change_addr:, fee_sats:)
  tx = Bitcoin::Tx.new

  # Inputs
  inputs.each do |u|
    outpoint = Bitcoin::OutPoint.from_txid(u[:txid], u[:vout])
    tx.in << Bitcoin::TxIn.new(out_point: outpoint)
  end

  # Outputs: payment + change
  to_script   = Bitcoin::Script.parse_from_addr(to_addr)
  change_scr  = Bitcoin::Script.parse_from_addr(change_addr)

  tx.out << Bitcoin::TxOut.new(value: amount_sats, script_pubkey: to_script)

  total_in = inputs.sum { |u| u[:value] }
  change   = total_in - amount_sats - fee_sats
  raise "Insufficient funds (need #{amount_sats + fee_sats} sats, have #{total_in})" if change < 0
  raise "Change would be dust (< #{DUST_LIMIT_SATS} sats). Increase amount or add funds." if change.positive? && change < DUST_LIMIT_SATS

  tx.out << Bitcoin::TxOut.new(value: change, script_pubkey: change_scr) if change > 0

  # Sign each input as P2WPKH
  script_pubkey = Bitcoin::Script.parse_from_addr(change_addr) # our own P2WPKH
  inputs.each_with_index do |u, i|
    # BIP143-style segwit sighash needs the *amount* of the prevout
    sig_hash  = tx.sighash_for_input(i, script_pubkey, sig_version: :witness_v0, amount: u[:value])
    signature = key.sign(sig_hash) + [Bitcoin::SIGHASH_TYPE[:all]].pack('C')
    tx.in[i].script_witness.stack << signature
    tx.in[i].script_witness.stack << key.pubkey.htb
    # Optional local verification
    unless tx.verify_input_sig(i, script_pubkey, amount: u[:value])
      raise "Signature verify failed for input #{i}"
    end
  end

  tx
end

# -----------------------------
# CLI
# -----------------------------
def cmd_init
  w = ensure_wallet!
  puts "Wallet initialized."
  puts "Address: #{w[:address]}"
  puts "WIF:     #{w[:wif]} (keep secret)"
end

def cmd_address
  puts my_address
end

def cmd_balance
  addr = my_address
  conf = confirmed_balance_sats(addr)
  mem  = mempool_delta_sats(addr)
  total = conf + mem
  puts "Address: #{addr}"
  puts "Confirmed:   #{conf} sats (#{'%.8f' % sat_to_btc(conf)} BTC)"
  puts "Unconf delta: #{mem} sats (#{'%.8f' % sat_to_btc(mem)} BTC)"
  puts "Total:       #{total} sats (#{'%.8f' % sat_to_btc(total)} BTC)"
end

def cmd_utxos
  addr = my_address
  utxos = address_utxos(addr)
  if utxos.empty?
    puts "No UTXOs."
  else
    utxos.each_with_index do |u, i|
      conf = u.dig("status", "confirmed")
      height = u.dig("status", "block_height")
      puts "[#{i}] #{u["txid"]}:#{u["vout"]}  value=#{u["value"]} sats  confirmed=#{conf}#{height ? " (h=#{height})" : ""}"
    end
  end
end

def select_inputs(needed_sats)
  utxos = address_utxos(my_address).sort_by { |u| u["value"] }.reverse
  raise "No UTXOs available" if utxos.empty?

  picked = []
  total = 0
  utxos.each do |u|
    picked << { txid: u["txid"], vout: u["vout"], value: u["value"] }
    total += u["value"]
    break if total >= needed_sats
  end

  raise "Insufficient funds; need #{needed_sats} sats, found #{total}" if total < needed_sats
  picked
end

def cmd_send(to_addr, amount_btc)
  amount_sats = (amount_btc.to_f * 100_000_000).round
  raise "Destination address invalid" unless Bitcoin.valid_address?(to_addr)

  needed = amount_sats + FIXED_FEE_SATS
  ins = select_inputs(needed)

  key = key_from_wallet
  tx  = build_and_sign_p2wpkh_tx!(
    key: key,
    inputs: ins,
    to_addr: to_addr,
    amount_sats: amount_sats,
    change_addr: my_address,
    fee_sats: FIXED_FEE_SATS
  )

  hex  = tx.to_hex
  txid = http_post_raw_tx(hex) # returns txid. :contentReference[oaicite:7]{index=7}

  puts "Broadcasted!"
  puts "TXID: #{txid}"
  puts "Raw:  #{hex}"
end

# -----------------------------
# Menu System
# -----------------------------
def show_menu
  puts "\n" + "="*50
  puts "           BITCOIN WALLET MENU"
  puts "="*50
  puts "1. Initialize/Create Wallet"
  puts "2. Show Wallet Address"
  puts "3. Check Balance"
  puts "4. List UTXOs"
  puts "5. Send Bitcoin"
  puts "6. Exit"
  puts "="*50
end

def get_user_input(prompt)
  print "#{prompt}: "
  gets.chomp.strip
end

def get_amount_input
  loop do
    amount_str = get_user_input("Enter amount in BTC (e.g., 0.001)")
    begin
      amount = amount_str.to_f
      if amount <= 0
        puts "❌ Amount must be greater than 0"
        next
      end
      return amount
    rescue ArgumentError
      puts "❌ Invalid amount format"
    end
  end
end

def get_address_input
  loop do
    address = get_user_input("Enter destination Bitcoin address")
    if Bitcoin.valid_address?(address)
      return address
    else
      puts "❌ Invalid Bitcoin address format"
    end
  end
end

def run_menu
  loop do
    show_menu
    choice = get_user_input("Select option (1-6)")
    
    case choice
    when "1"
      puts "\n🔄 Initializing wallet..."
      cmd_init
      puts "✅ Wallet ready!"
      
    when "2"
      puts "\n📍 Your wallet address:"
      cmd_address
      
    when "3"
      puts "\n💰 Checking balance..."
      begin
        cmd_balance
      rescue => e
        puts "❌ Error: #{e.message}"
      end
      
    when "4"
      puts "\n📋 Listing UTXOs..."
      begin
        cmd_utxos
      rescue => e
        puts "❌ Error: #{e.message}"
      end
      
    when "5"
      puts "\n🚀 Sending Bitcoin..."
      begin
        amount = get_amount_input
        address = get_address_input
        
        puts "\n📝 Transaction Summary:"
        puts "To: #{address}"
        puts "Amount: #{amount} BTC"
        puts "Fee: #{FIXED_FEE_SATS} sats (#{sat_to_btc(FIXED_FEE_SATS)} BTC)"
        
        confirm = get_user_input("Confirm transaction? (yes/no)")
        if confirm.downcase == "yes"
          cmd_send(address, amount)
          puts "✅ Transaction sent successfully!"
        else
          puts "❌ Transaction cancelled"
        end
      rescue => e
        puts "❌ Error: #{e.message}"
      end
      
    when "6"
      puts "\n👋 Goodbye!"
      exit 0
      
    else
      puts "❌ Invalid option. Please select 1-6."
    end
    
    puts "\nPress Enter to continue..."
    gets
  end
end

# -----------------------------
# Main entry
# -----------------------------
if ARGV.empty?
  # No arguments - run interactive menu
  run_menu
else
  # Command line mode (original functionality)
  cmd = ARGV.shift
  case cmd
  when "init"    then cmd_init
  when "address" then cmd_address
  when "balance" then cmd_balance
  when "utxos"   then cmd_utxos
  when "send"    then
    to = ARGV.shift or abort("Usage: ruby wallet.rb send <toAddress> <amount_btc>")
    amt = ARGV.shift or abort("Usage: ruby wallet.rb send <toAddress> <amount_btc>")
    cmd_send(to, amt)
  when "menu"    then run_menu
  else
    warn <<~USAGE
      Usage:
        ruby wallet.rb                    # Run interactive menu
        ruby wallet.rb menu               # Run interactive menu
        ruby wallet.rb init               # generate 1 address & save wallet
        ruby wallet.rb address            # print your address
        ruby wallet.rb balance            # confirmed + mempool delta
        ruby wallet.rb utxos              # list spendable UTXOs
        ruby wallet.rb send <to> <btc>   # send with EXACT FEE of 0.00001 sBTC
    USAGE
    exit 1
  end
end
