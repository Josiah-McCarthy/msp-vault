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

  # Render errors the way production does (consider_all_requests_local = false), so the body check
  # tests what an attacker sees. The test env's detailed error page prints source extracts of the
  # stack trace, including this spec's own `secret: "do-not-leak"` line: a false positive, not a leak.
  around do |example|
    env_config = Rails.application.env_config
    original = env_config["action_dispatch.show_detailed_exceptions"]
    env_config["action_dispatch.show_detailed_exceptions"] = false
    example.run
  ensure
    env_config["action_dispatch.show_detailed_exceptions"] = original
  end

  it "does not let one MSP read another MSP's credential" do
    sign_in(acme_user)
    get credential_path(bluepeak_cred)

    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include("do-not-leak")
  end
end
