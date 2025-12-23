class CreateBookmarks < ActiveRecord::Migration[8.1]
  def change
    create_table :bookmarks do |t|
      t.references :user, null: false, foreign_key: true
      t.references :book, null: false, foreign_key: true
      t.string :cfi_location
      t.text :note

      t.timestamps
    end
    add_index :bookmarks, [:user_id, :book_id]
  end
end
