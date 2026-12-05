class CreateSnippets < ActiveRecord::Migration[8.1]
  def change
    create_table :snippets do |t|
      t.string :slug, null: false
      t.string :group_name
      t.string :project_name
      t.string :title
      t.text :source, null: false

      t.timestamps
    end

    add_index :snippets, :slug, unique: true
    add_index :snippets, [:group_name, :project_name], unique: true, where: "group_name IS NOT NULL AND project_name IS NOT NULL"
  end
end
