# A stored password for a client system (firewall admin, M365 global admin, RMM, etc).
class Credential < ApplicationRecord
  belongs_to :account
  belongs_to :company

  validates :name, presence: true

  def masked_secret
    secret.present? ? "•" * 10 : ""
  end
end
