require "rails_helper"

# TEMPLATE. Copy this pattern for each fix.
# 1. Write the attack as a spec. Run it: it should FAIL against the vulnerable code.
# 2. Fix the code. Run it again: it should PASS.
# 3. Commit both in the same PR, so CI proves the bug stays fixed.
RSpec.describe "Tenant isolation template", type: :request do
  let(:acme)     { create_msp("Acme IT Services") }
  let(:bluepeak) { create_msp("Bluepeak Managed Services") }

  let(:acme_user)     { create_user(acme, role: "admin") }
  let(:bluepeak_cred) { create_credential(bluepeak, create_company(bluepeak), secret: "do-not-leak") }

  it "does not let one MSP read another MSP's credential", skip: "Remove this skip in your Lab 01 fix PR" do
    sign_in(acme_user)
    get credential_path(bluepeak_cred)

    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include("do-not-leak")
  end
end
