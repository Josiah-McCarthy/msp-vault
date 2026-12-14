# PT-2026-021: remove plaintext secrets and tokens from the database.
class EncryptSecretsAtRest < ActiveRecord::Migration[8.0]
  def up
    # Credentials: widen the column (ciphertext is larger) and re-encrypt in place.
    change_column :credentials, :secret, :text
    Credential.reset_column_information
    Credential.find_each do |c|
      plaintext = c.secret            # readable: support_unencrypted_data is on
      next if plaintext.blank?
      c.update_columns(secret: Credential.type_for_attribute(:secret).serialize(plaintext))
    end

    # API tokens: replace the raw token with a one-way digest.
    add_column :api_tokens, :token_digest, :string
    ApiToken.reset_column_information
    ApiToken.find_each do |t|
      t.update_columns(token_digest: ApiToken.digest(t.read_attribute(:token)))
    end
    change_column_null :api_tokens, :token_digest, false
    add_index :api_tokens, :token_digest, unique: true
    remove_index :api_tokens, :token
    remove_column :api_tokens, :token
  end

  def down
    raise ActiveRecord::IrreversibleMigration, "token digests cannot be turned back into raw tokens"
  end
end
