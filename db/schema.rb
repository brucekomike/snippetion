# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_07_000002) do
  create_table "snippets", force: :cascade do |t|
    t.string "slug", null: false
    t.string "group_name"
    t.string "project_name"
    t.string "title"
    t.text "source", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "user_id"
    t.string "visibility", default: "public", null: false
    t.index ["group_name", "project_name"], name: "index_snippets_on_group_name_and_project_name", unique: true, where: "group_name IS NOT NULL AND project_name IS NOT NULL"
    t.index ["slug"], name: "index_snippets_on_slug", unique: true
    t.index ["user_id"], name: "index_snippets_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "username", null: false
    t.string "email"
    t.string "name"
    t.string "password_digest"
    t.string "oidc_provider"
    t.string "oidc_uid"
    t.string "api_token", null: false
    t.string "totp_secret"
    t.boolean "totp_enabled", default: false, null: false
    t.integer "last_totp_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["api_token"], name: "index_users_on_api_token", unique: true
    t.index ["oidc_provider", "oidc_uid"], name: "index_users_on_oidc_provider_and_oidc_uid", unique: true, where: "oidc_provider IS NOT NULL AND oidc_uid IS NOT NULL"
    t.index ["username"], name: "index_users_on_username", unique: true
  end

  add_foreign_key "snippets", "users"
end
