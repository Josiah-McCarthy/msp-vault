# Builds two MSP tenants and logs users in. Use these in your fix specs.
module LabHelpers
  PASSWORD = "LabPass123!".freeze

  def create_msp(name)
    Account.create!(name: name)
  end

  def create_user(account, role: "tech", email: nil)
    User.create!(
      account: account,
      name: "#{role.capitalize} #{SecureRandom.hex(2)}",
      email: email || "#{SecureRandom.hex(4)}@#{account.name.parameterize}.test",
      role: role,
      password: PASSWORD
    )
  end

  def create_company(account, name: "Client #{SecureRandom.hex(2)}")
    account.companies.create!(name: name)
  end

  def create_credential(account, company, name: "Cred #{SecureRandom.hex(2)}", secret: "s3cret-#{SecureRandom.hex(3)}")
    account.credentials.create!(company: company, name: name, username: "admin", secret: secret)
  end

  def sign_in(user)
    post login_path, params: { email: user.email, password: PASSWORD }
  end
end
