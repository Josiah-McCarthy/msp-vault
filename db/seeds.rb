# Synthetic lab data only. Every name, password and token here is fake.
PASSWORD = "LabPass123!"

def seed_msp(name)
  Account.find_or_create_by!(name: name)
end

def seed_user(account, name, email, role)
  User.find_or_create_by!(email: email) do |u|
    u.account = account
    u.name = name
    u.role = role
    u.password = PASSWORD
  end
end

def seed_cred(account, company, name, username, secret, url, notes = nil)
  account.credentials.find_or_create_by!(company: company, name: name) do |c|
    c.username = username
    c.secret = secret
    c.url = url
    c.notes = notes
  end
end

# MSP 1: Acme IT Services
acme = seed_msp("Acme IT Services")
alice = seed_user(acme, "Alice Admin", "alice@acme.test", "admin")
tom   = seed_user(acme, "Tom Tech", "tom@acme.test", "tech")

dental = acme.companies.find_or_create_by!(name: "Riverside Dental")
law    = acme.companies.find_or_create_by!(name: "Harbor Law Group")
tom.company_memberships.find_or_create_by!(company: dental) # Tom works Riverside Dental only

seed_cred(acme, dental, "Riverside firewall admin", "admin", "Fw-Rv-8812!", "https://10.10.0.1",
          "<b>Rotate quarterly.</b> Ask the office manager before rebooting.")
seed_cred(acme, dental, "Riverside M365 global admin", "it@riversidedental.test", "M365-Rv-4471!", "https://admin.microsoft.com")
seed_cred(acme, law, "Harbor Law domain admin", "HARBOR\\da-acme", "Dom-Hb-9930!", "rdp://dc01.harbor.local",
          "Break-glass account. Partners only.")
seed_cred(acme, law, "Harbor Law backup console", "backupadmin", "Bk-Hb-2218!", "https://backup.harbor.test")

ApiToken.find_or_create_by!(account: acme, name: "PSA sync") { |t| t.token_digest = ApiToken.digest("acme_" + "a" * 43) }

# MSP 2: Bluepeak Managed Services (a different tenant)
bluepeak = seed_msp("Bluepeak Managed Services")
mallory  = seed_user(bluepeak, "Mallory Tech", "mallory@bluepeak.test", "admin")

clinic = bluepeak.companies.find_or_create_by!(name: "Northside Clinic")
seed_cred(bluepeak, clinic, "Northside EHR admin", "ehr_admin", "Ehr-Ns-6604!", "https://ehr.northside.test")
seed_cred(bluepeak, clinic, "Northside Wi-Fi", "", "WiFi-Ns-1357!", "")

ApiToken.find_or_create_by!(account: bluepeak, name: "RMM integration") { |t| t.token_digest = ApiToken.digest("bluepeak_" + "b" * 39) }

puts "Seeded: #{Account.count} MSPs, #{User.count} users, #{Company.count} companies, #{Credential.count} credentials"
puts "Every user's password is #{PASSWORD}"
