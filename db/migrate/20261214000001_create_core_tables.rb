class CreateCoreTables < ActiveRecord::Migration[8.0]
  def change
    create_table :accounts do |t|
      t.string :name, null: false
      t.timestamps
    end

    create_table :users do |t|
      t.references :account, null: false, foreign_key: true
      t.string :name, null: false
      t.string :email, null: false
      t.string :password_digest, null: false
      t.string :role, null: false, default: "tech"
      t.timestamps
    end
    add_index :users, :email, unique: true

    create_table :companies do |t|
      t.references :account, null: false, foreign_key: true
      t.string :name, null: false
      t.timestamps
    end

    create_table :company_memberships do |t|
      t.references :user, null: false, foreign_key: true
      t.references :company, null: false, foreign_key: true
      t.timestamps
    end
    add_index :company_memberships, %i[user_id company_id], unique: true

    create_table :credentials do |t|
      t.references :account, null: false, foreign_key: true
      t.references :company, null: false, foreign_key: true
      t.string :name, null: false
      t.string :username
      t.string :secret
      t.string :url
      t.text :notes
      t.timestamps
    end

    create_table :api_tokens do |t|
      t.references :account, null: false, foreign_key: true
      t.string :name, null: false
      t.string :token, null: false
      t.timestamps
    end
    add_index :api_tokens, :token, unique: true
  end
end
