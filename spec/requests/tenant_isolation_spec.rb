require "rails_helper"

RSpec.describe "PT-2026-014 tenant isolation", type: :request do
  let(:acme)     { create_msp("Acme IT Services") }
  let(:bluepeak) { create_msp("Bluepeak Managed Services") }
  let(:alice)    { create_user(acme, role: "admin") }
  let(:tom)      { create_user(acme, role: "tech") }
  let(:mallory)  { create_user(bluepeak, role: "admin") }
  let(:dental)   { create_company(acme) }
  let(:law)      { create_company(acme) }
  let!(:dental_cred) { create_credential(acme, dental, secret: "DENTAL-SECRET") }
  let!(:law_cred)    { create_credential(acme, law, secret: "LAW-SECRET") }

  before { tom.company_memberships.create!(company: dental) }

  it "V1: another MSP cannot open a credential" do
    sign_in(mallory)
    get credential_path(law_cred)
    expect(response).to have_http_status(:not_found)
  end

  it "V1b: a tech cannot open an unassigned company's credential" do
    sign_in(tom)
    get credential_path(law_cred)
    expect(response).to have_http_status(:not_found)
  end

  it "V2: a tech's list hides unassigned companies" do
    sign_in(tom)
    get credentials_path
    expect(response.body).not_to include(law_cred.name)
  end

  it "V3: cannot file a credential under another MSP's company" do
    sign_in(mallory)
    post credentials_path, params: { credential: { name: "planted", company_id: law.id } }
    expect(Credential.find_by(name: "planted")).to be_nil
  end

  it "V4: export only includes the requester's credentials" do
    sign_in(mallory)
    post exports_path, params: { ids: [law_cred.id] }
    file = Rails.root.join("public", URI(response.location).path.delete_prefix("/"))
    expect(File.read(file)).not_to include("LAW-SECRET")
  end

  it "V5: API list is scoped to the token's MSP" do
    token = ApiToken.generate(account: bluepeak, name: "spec")
    get api_v1_credentials_path(company_id: law.id), headers: { "Authorization" => "Bearer #{token.token}" }
    expect(response.body).not_to include("LAW-SECRET")
  end

  it "V6: dashboard cache is not shared across MSPs" do
    sign_in(alice)
    get root_path
    sign_in(mallory)
    get root_path
    expect(response.body).not_to include("Acme IT Services")
  end

  it "V7: users cannot change their own role or MSP" do
    sign_in(tom)
    patch profile_path, params: { user: { role: "admin", account_id: bluepeak.id } }
    tom.reload
    expect(tom.role).to eq("tech")
    expect(tom.account_id).to eq(acme.id)
  end
end
