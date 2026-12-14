# A client company that an MSP manages. The second tenant boundary.
class Company < ApplicationRecord
  belongs_to :account
  has_many :credentials, dependent: :destroy
  has_many :company_memberships, dependent: :destroy

  validates :name, presence: true
end
