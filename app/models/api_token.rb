require "digest"

# Integration token (PSA sync, RMM, the browser extension, an MCP server).
#
# PT-2026-021: the server never stores a usable token. It stores only a SHA-256
# digest and verifies a presented token by comparing digests. The raw token is
# shown once, at creation, and is never persisted or recoverable.
class ApiToken < ApplicationRecord
  belongs_to :account

  validates :name, :token_digest, presence: true

  # Virtual: the raw token, populated only on generate() (never a DB column).
  attr_accessor :token

  def self.digest(raw)
    Digest::SHA256.hexdigest(raw.to_s)
  end

  # Returns the record with .token set to the raw value for one-time display.
  def self.generate(account:, name:)
    raw = SecureRandom.hex(24)
    record = create!(account: account, name: name, token_digest: digest(raw))
    record.token = raw
    record
  end

  # Look up a token by its digest. Returns the ApiToken or nil.
  def self.authenticate(raw)
    return nil if raw.to_s.empty?
    find_by(token_digest: digest(raw))
  end
end
