#!/usr/bin/env ruby

require 'bitcoin'
require 'securerandom'

puts "Testing Bitcoin key generation..."

begin
  # Try creating from WIF
  test_wif = "5KJvsngHeMpm884wtkJNzQGaCErckhHJBGFsvd3VyK5qMZXj3hS"
  key = Bitcoin::Key.from_wif(test_wif)
  puts "Key created from WIF successfully"
  puts "Key type: #{key.key_type}"
  puts "Has private key: #{!key.priv_key.nil?}"
  puts "Private key (hex): #{key.priv_key.unpack1('H*')}"
  puts "Public key: #{key.pubkey}"
  puts "WIF: #{key.to_wif}"
  
  # Try to generate address
  puts "\nTrying to generate address..."
  puts "Available methods: #{key.methods.grep(/address|hash|pub/)}"
  
  # Try different methods
  if key.respond_to?(:to_address)
    puts "Address: #{key.to_address}"
  elsif key.respond_to?(:address)
    puts "Address: #{key.address}"
  elsif key.respond_to?(:pubkey)
    puts "Public key: #{key.pubkey}"
    # Try to create address from public key
    pubkey_hash = Bitcoin.hash160(key.pubkey)
    puts "Public key hash: #{pubkey_hash.unpack1('H*')}"
    # Create P2PKH address
    address = Bitcoin::Protocol::Addr.new(pubkey_hash)
    puts "Generated address: #{address}"
  end
  
rescue => e
  puts "Error: #{e.message}"
  puts e.backtrace.first(5)
end

puts "\nChecking Bitcoin module methods..."
puts "Bitcoin methods: #{Bitcoin.methods.grep(/hash|addr|address/)}"

puts "\nChecking Bitcoin::Protocol::Addr..."
if defined?(Bitcoin::Protocol::Addr)
  puts "Addr methods: #{Bitcoin::Protocol::Addr.instance_methods.grep(/new|to_s/)}"
end
