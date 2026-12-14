# A stored password for a client system (firewall admin, M365 global admin, RMM, etc).
class Credential < ApplicationRecord
  belongs_to :account
  belongs_to :company

  # PT-2026-021: encrypt the secret at rest. Keys come from the environment
  # (see config/application.rb), never the repo. Non-deterministic: the column
  # holds ciphertext, so a DB leak / replica / SQLi exposes nothing usable.
  encrypts :secret

  validates :name, presence: true
  # Backstop for PT-2026-014 V3: holds even if a controller forgets to scope company_id.
  validate :company_in_same_account

  def masked_secret
    secret.present? ? "•" * 10 : ""
  end

  private

  def company_in_same_account
    if company && company.account_id != account_id
      errors.add(:company, "must belong to the same MSP")
    end
  end
end
