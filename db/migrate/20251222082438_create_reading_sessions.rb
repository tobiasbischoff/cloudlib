class CreateReadingSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :reading_sessions do |t|
      t.references :user, null: false, foreign_key: true
      t.references :book, null: false, foreign_key: true
      t.string :cfi_location
      t.integer :progress_percentage
      t.datetime :last_read_at
      t.boolean :completed
      t.datetime :completed_at

      t.timestamps
    end
    add_index :reading_sessions, [:user_id, :book_id], unique: true
    add_index :reading_sessions, [:user_id, :last_read_at]
  end
end
