require "rails_helper"

# PT-2026-021: nothing usable sits in the database at rest.
RSpec.describe "Encryption at rest", type: :model do
  let(:acme)    { create_msp("Acme IT Services") }
  let(:company) { create_company(acme) }

  it "stores the credential secret as ciphertext, not plaintext" do
    cred = create_credential(acme, company, secret: "Fw-Rv-8812!")
    raw = ActiveRecord::Base.connection.select_value(
      "SELECT secret FROM credentials WHERE id = #{cred.id}"
    )
    expect(raw).not_to include("Fw-Rv-8812!")          # column holds ciphertext
    expect(cred.reload.secret).to eq("Fw-Rv-8812!")    # app still reads it
  end

  it "keeps no plaintext token column, only a digest" do
    expect(ApiToken.column_names).not_to include("token")
    expect(ApiToken.column_names).to include("token_digest")
  end

  it "authenticates a token by digest and stores no raw token" do
    token = ApiToken.generate(account: acme, name: "spec")
    raw = token.token
    expect(ApiToken.authenticate(raw)).to eq(token)
    expect(ApiToken.authenticate("wrong")).to be_nil

    stored = ActiveRecord::Base.connection.select_value(
      "SELECT token_digest FROM api_tokens WHERE id = #{token.id}"
    )
    expect(stored).not_to eq(raw)
    expect(stored).to eq(ApiToken.digest(raw))
  end
end
