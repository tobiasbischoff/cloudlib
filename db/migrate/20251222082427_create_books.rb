class CreateBooks < ActiveRecord::Migration[8.1]
  def change
    create_table :books do |t|
      t.string :title
      t.string :author
      t.string :publisher
      t.string :isbn
      t.text :description
      t.string :language
      t.date :published_date
      t.string :file_path
      t.string :file_hash
      t.integer :file_size
      t.string :cover_image_path
      t.datetime :discovered_at

      t.timestamps
    end
    add_index :books, :file_hash, unique: true
    add_index :books, :title
    add_index :books, :author
  end
end
