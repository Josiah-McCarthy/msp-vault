# Integration token (PSA sync, RMM, the browser extension, an MCP server).
class ApiToken < ApplicationRecord
  belongs_to :account

  validates :name, :token, presence: true

  def self.generate(account:, name:)
    create!(account: account, name: name, token: SecureRandom.hex(24))
  end
end
