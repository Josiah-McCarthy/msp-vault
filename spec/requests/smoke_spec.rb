require "rails_helper"

# Baseline: the happy paths work. These must stay green after every fix.
RSpec.describe "Smoke", type: :request do
  let(:acme)    { create_msp("Acme IT Services") }
  let(:admin)   { create_user(acme, role: "admin") }
  let(:company) { create_company(acme) }
  let!(:cred)   { create_credential(acme, company, name: "Firewall admin") }

  it "redirects to login when signed out" do
    get credentials_path
    expect(response).to redirect_to(login_path(return_to: "/credentials"))
  end

  it "lets an admin sign in and see their own credentials" do
    sign_in(admin)
    get credentials_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Firewall admin")
  end

  it "shows a credential the user owns" do
    sign_in(admin)
    get credential_path(cred)
    expect(response).to have_http_status(:ok)
  end

  it "serves the API with a valid token" do
    token = ApiToken.generate(account: acme, name: "spec")
    get api_v1_credential_path(cred), headers: { "Authorization" => "Bearer #{token.token}" }
    expect(response).to have_http_status(:ok)
  end
end
