#!/usr/bin/env ruby
# frozen_string_literal: true

require 'bundler/setup'
require 'httparty'
require 'json'
require 'openssl'
require 'securerandom'
require 'secp256k1' # real ECDSA via libsecp256k1

class BitcoinWallet
  include HTTParty

  MEMPOOL_BASE_URL = "https://mempool.space/signet/api"
  SIGNET_P2PKH_VER = 0x6f   # testnet/signet P2PKH version
  SIGNET_WIF_VER   = 0xef   # testnet/signet WIF prefix

  def initialize
    @wallet_dir       = "./wallet_data"
    @private_key_file = "#{@wallet_dir}/private_key.wif"
    @address_file     = "#{@wallet_dir}/address.txt"

    Dir.mkdir(@wallet_dir) unless Dir.exist?(@wallet_dir)

    self.class.base_uri MEMPOOL_BASE_URL
    self.class.headers 'Content-Type' => 'application/json'

    @secp = Secp256k1::Context.create(flags: Secp256k1::ALL_FLAGS)
  end

  # ---------------- Wallet lifecycle ----------------

  def generate_or_load_wallet
    if File.exist?(@private_key_file) && File.exist?(@address_file)
      load_existing_wallet
    else
      generate_new_wallet
    end
    detect_pubkey_format!
  end

  def load_existing_wallet
    puts "Loading existing wallet..."
    wif       = File.read(@private_key_file).strip
    @priv_hex = decode_wif(wif)
    @address  = File.read(@address_file).strip
    puts "Wallet Address: #{@address}"
    puts "Private Key: #{wif}"
  end

  def generate_new_wallet
    puts "Generating new wallet..."
    @priv_hex = SecureRandom.hex(32)
    # default to UNCOMPRESSED (classic testnet-style)
    @address  = private_key_to_address(@priv_hex, compressed: false)
    File.write(@private_key_file, encode_wif(@priv_hex))
    File.write(@address_file, @address)
    puts "New wallet generated and saved to #{@wallet_dir}"
    puts "Wallet Address: #{@address}"
    puts "Private Key: #{encode_wif(@priv_hex)}"
  end

  # ---------------- Crypto helpers ----------------

  def sha256(b)        = OpenSSL::Digest::SHA256.digest(b)
  def double_sha256(b) = sha256(sha256(b))
  def ripemd160(b)     = OpenSSL::Digest::RMD160.digest(b)
  def hash160(b)       = ripemd160(sha256(b))

  def base58_encode(data)
    alphabet = '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz'
    int = data.bytes.reduce(0) { |a,byte| a*256 + byte }
    s = +''
    while int > 0
      int, r = int.divmod(58)
      s.prepend(alphabet[r])
    end
    data.bytes.take_while { |b| b == 0 }.count.times { s.prepend('1') }
    s
  end

  def base58_decode(str)
    alphabet = '123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz'
    int = str.each_char.reduce(0) do |a, ch|
      i = alphabet.index(ch) or raise "Invalid Base58 char: #{ch}"
      a*58 + i
    end
    out = +''
    while int > 0
      int, r = int.divmod(256)
      out.prepend(r.chr)
    end
    str.each_char.take_while { |c| c == '1' }.count.times { out.prepend("\x00") }
    out
  end

  def encode_wif(priv_hex)
    key_bytes = [priv_hex].pack('H*')
    payload   = [SIGNET_WIF_VER].pack('C') + key_bytes # raw (no 0x01)
    base58_encode(payload + double_sha256(payload)[0,4])
  end

  def decode_wif(wif)
    raw = base58_decode(wif)
    raise "Bad WIF length" unless raw.bytesize >= 37
    raise "Wrong WIF version" unless raw.getbyte(0) == SIGNET_WIF_VER
    payload = raw[0...-4] # strip checksum
    payload[1,32].unpack1('H*') # ignore optional compression flag if present
  end

  def encode_varint(v)
    if v < 0xfd
      [v].pack('C')
    elsif v <= 0xffff
      [0xfd, v].pack('Cv')
    elsif v <= 0xffffffff
      [0xfe, v].pack('CV')
    else
      [0xff, v].pack('CQ<')
    end
  end

  def push_data(buf)
    len = buf.bytesize
    if len < 0x4c
      [len].pack('C') + buf
    elsif len <= 0xff
      "\x4c" + [len].pack('C') + buf
    elsif len <= 0xffff
      "\x4d" + [len].pack('v') + buf
    else
      "\x4e" + [len].pack('V') + buf
    end
  end

  # ---------------- Keys & addresses (real secp256k1) ----------------

  def pubkey_bytes(compressed:)
    priv = [@priv_hex].pack('H*')
    @secp.pubkey_create(priv, compressed: compressed)
  end

  def private_key_to_address(priv_hex, compressed:)
    saved = @priv_hex
    @priv_hex = priv_hex
    pk = pubkey_bytes(compressed: compressed)
    @priv_hex = saved
    h160 = hash160(pk)
    payload = [SIGNET_P2PKH_VER].pack('C') + h160
    base58_encode(payload + double_sha256(payload)[0,4])
  end

  def address_hash160(addr)
    raw = base58_decode(addr)
    raise "Invalid address" if raw.nil? || raw.bytesize < 25
    ver = raw.getbyte(0)
    raise "Unexpected address version #{ver}" unless ver == SIGNET_P2PKH_VER
    raw[1,20]
  end

  def address_to_script(addr)
    h160 = address_hash160(addr)
    [0x76,0xa9,0x14].pack('C3') + h160 + [0x88,0xac].pack('C2') # P2PKH
  end

  def detect_pubkey_format!
    a160 = address_hash160(@address)
    uncompressed = pubkey_bytes(compressed: false)
    compressed   = pubkey_bytes(compressed: true)
    if hash160(uncompressed) == a160
      @use_compressed_pubkey = false
    elsif hash160(compressed) == a160
      @use_compressed_pubkey = true
    else
      @use_compressed_pubkey = false # default
    end
  end

  def verify_wallet!
    priv = [@priv_hex].pack('H*')
    pub_un  = @secp.pubkey_create(priv, compressed: false)
    pub_com = @secp.pubkey_create(priv, compressed: true)

    h_addr = address_hash160(@address)
    h_un   = hash160(pub_un)
    h_com  = hash160(pub_com)

    puts "\nWallet sanity check:"
    puts "  address:   #{@address}"
    puts "  addr h160: #{h_addr.unpack1('H*')}"
    puts "  uncmp h160:#{h_un.unpack1('H*')}"
    puts "  cmp   h160:#{h_com.unpack1('H*')}"

    if h_addr == h_un
      @use_compressed_pubkey = false
      puts "  ✔ address matches UNCOMPRESSED pubkey"
    elsif h_addr == h_com
      @use_compressed_pubkey = true
      puts "  ✔ address matches COMPRESSED pubkey"
    else
      puts "  ✖ address DOES NOT match this private key — cannot spend these UTXOs."
      raise "Address/private-key mismatch"
    end
  end

  # ---------------- Mempool API ----------------

  def get_utxos(address)
    r = self.class.get("/address/#{address}/utxo")
    return r.parsed_response if r.success?
    puts "Failed to fetch UTXOs: #{r.code} - #{r.message}"
    []
  end

  def broadcast_transaction(tx_hex)
    r = self.class.post("/tx", body: tx_hex, headers: { 'Content-Type' => 'text/plain' })
    if r.success?
      puts "Transaction broadcasted successfully"
      puts "TXID: #{r.parsed_response}"
      true
    else
      puts "Failed to broadcast transaction: #{r.code} - #{r.message}"
      puts "Response: #{r.body}"
      false
    end
  end

  # ---------------- Balance & send ----------------

  def get_balance
    puts "Checking balance for address: #{@address}"
    utxos = get_utxos(@address)
    if utxos.empty?
      puts "No UTXOs found. Balance: 0.00000000 BTC"
      return 0.0
    end
    total = utxos.sum { |u| u['value'].to_i }
    puts "Balance: #{(total / 100_000_000.0).round(8)} BTC (#{total} satoshis)"
    puts "Available UTXOs: #{utxos.length}"
    total / 100_000_000.0
  end

  def send_funds(recipient_address, amount_btc)
    puts "Preparing to send #{amount_btc} BTC to #{recipient_address}"

    amount_sats = (amount_btc * 100_000_000).to_i
    fee_sats    = 1000 # fixed fee (0.00001 BTC)

    utxos = get_utxos(@address)
    if utxos.empty?
      puts "No UTXOs available to spend"
      return false
    end

    total_input = utxos.sum { |u| u['value'].to_i }
    total_out   = amount_sats + fee_sats

    puts "Total input: #{total_input} satoshis"
    puts "Amount to send: #{amount_sats} satoshis"
    puts "Miner fee: #{fee_sats} satoshis"
    puts "Total output: #{total_out} satoshis"

    if total_input < total_out
      puts "Error: Insufficient funds! Need #{total_out - total_input} more sats."
      return false
    end

    change = total_input - total_out
    puts "Change: #{change} satoshis" if change > 0

    @recipient_address = recipient_address
    @amount_satoshis   = amount_sats
    @change_amount     = change

    begin
      tx_hex = build_and_sign_tx_hex(utxos)
      if broadcast_transaction(tx_hex)
        puts "Transaction hex (first 64): #{tx_hex[0,64]}..."
        true
      else
        false
      end
    rescue => e
      puts "Error creating/broadcasting transaction: #{e.message}"
      puts e.backtrace.join("\n")
      false
    end
  end

  # ---------------- TX build/sign (Legacy P2PKH) ----------------

  def build_and_sign_tx_hex(utxos)
    outputs = []
    recipient_script = address_to_script(@recipient_address)
    outputs << [@amount_satoshis, recipient_script]
    if @change_amount > 0
      change_script = address_to_script(@address)
      outputs << [@change_amount, change_script]
    end

    version  = [1].pack('V')
    locktime = [0].pack('V')
    outs_ser = serialize_outputs(outputs)

    scriptsigs = []
    utxos.each_with_index do |u, idx|
      script_code = address_to_script(@address)
      preimage    = legacy_sighash_preimage(utxos, idx, script_code, outs_ser, version, locktime)
      digest32    = double_sha256(preimage)
      sig_der     = der_sign_low_s(digest32) + "\x01" # SIGHASH_ALL
      pubkey      = pubkey_bytes(compressed: @use_compressed_pubkey)
      scriptsigs << (push_data(sig_der) + push_data(pubkey))
    end

    tx = []
    tx << version
    tx << encode_varint(utxos.length)
    utxos.each_with_index do |u, i|
      tx << [u['txid']].pack('H*').reverse
      tx << [u['vout'].to_i].pack('V')
      tx << encode_varint(scriptsigs[i].bytesize)
      tx << scriptsigs[i]
      tx << [0xffffffff].pack('V')
    end
    tx << outs_ser
    tx << locktime
    tx.join.unpack1('H*')
  end

  def serialize_outputs(outputs)
    out = []
    out << encode_varint(outputs.length)
    outputs.each do |value, script|
      out << [value].pack('Q<')
      out << encode_varint(script.bytesize)
      out << script
    end
    out.join
  end

  def legacy_sighash_preimage(utxos, signing_index, script_code, outs_ser, version, locktime)
    data = []
    data << version
    data << encode_varint(utxos.length)
    utxos.each_with_index do |u, idx|
      data << [u['txid']].pack('H*').reverse
      data << [u['vout'].to_i].pack('V')
      if idx == signing_index
        data << encode_varint(script_code.bytesize)
        data << script_code
      else
        data << encode_varint(0) # empty script for others
      end
      data << [0xffffffff].pack('V') # sequence
    end
    data << outs_ser
    data << locktime
    data << [1].pack('V') # SIGHASH_ALL
    data.join
  end

  def der_sign_low_s(digest32)
    priv = [@priv_hex].pack('H*')
    sig  = @secp.sign_ecdsa(digest32, priv)    # 64 bytes (r||s)
    @secp.signature_serialize_der(sig)         # DER, low-S normalized
  end

  # ---------------- UI ----------------

  def show_menu
    puts "\n" + "="*50
    puts "Bitcoin Signet Wallet"
    puts "="*50
    puts "1. Check Balance"
    puts "2. Send Funds"
    puts "3. Show Address"
    puts "4. Exit"
    puts "="*50
  end

  def run
    puts "Welcome to Bitcoin Signet Wallet!"
    generate_or_load_wallet
    verify_wallet!  # stop immediately if address != key

    loop do
      show_menu
      print "Choose an option (1-4): "
      case STDIN.gets&.chomp.to_i
      when 1
        get_balance
      when 2
        print "Enter recipient address: "
        rcpt = STDIN.gets&.chomp
        print "Enter amount in BTC: "
        amt = STDIN.gets&.chomp.to_f
        if amt <= 0
          puts "Invalid amount. Please enter a positive number."
          next
        end
        send_funds(rcpt, amt)
      when 3
        puts "Your address: #{@address}"
      when 4
        puts "Goodbye!"
        break
      else
        puts "Invalid option. Please choose 1-4."
      end
    end
  end
end

if __FILE__ == $0
  BitcoinWallet.new.run
end
