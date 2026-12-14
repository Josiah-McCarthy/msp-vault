# An MSP. The top-level tenant.
class Account < ApplicationRecord
  has_many :users, dependent: :destroy
  has_many :companies, dependent: :destroy
  has_many :credentials, dependent: :destroy
  has_many :api_tokens, dependent: :destroy

  validates :name, presence: true
end
