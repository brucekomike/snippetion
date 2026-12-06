class AddUserAndVisibilityToSnippets < ActiveRecord::Migration[8.1]
  def change
    add_reference :snippets, :user, null: true, foreign_key: true
    add_column :snippets, :visibility, :string, null: false, default: "public"
  end
end
