class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :username, null: false
      t.string :email
      t.string :name
      t.string :password_digest
      t.string :oidc_provider
      t.string :oidc_uid
      t.string :api_token, null: false
      t.string :totp_secret
      t.boolean :totp_enabled, null: false, default: false
      t.integer :last_totp_at

      t.timestamps
    end

    add_index :users, :username, unique: true
    add_index :users, :api_token, unique: true
    add_index :users, [:oidc_provider, :oidc_uid], unique: true, where: "oidc_provider IS NOT NULL AND oidc_uid IS NOT NULL"
  end
end
