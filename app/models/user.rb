# A technician or admin who works for one MSP.
# Admins see every client company in their MSP.
# Techs see only the client companies they are assigned to.
class User < ApplicationRecord
  ROLES = %w[tech admin].freeze

  belongs_to :account
  has_many :company_memberships, dependent: :destroy
  has_many :companies, through: :company_memberships

  has_secure_password

  validates :name, :email, presence: true
  validates :email, uniqueness: true
  validates :role, inclusion: { in: ROLES }

  def admin?
    role == "admin"
  end

  def accessible_companies
    admin? ? account.companies : companies
  end

  def accessible_credentials
    account.credentials.where(company_id: accessible_companies.select(:id))
  end
end
