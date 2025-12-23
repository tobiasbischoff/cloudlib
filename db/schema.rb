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

ActiveRecord::Schema[8.1].define(version: 2025_12_22_092652) do
  create_table "bookmarks", force: :cascade do |t|
    t.integer "book_id", null: false
    t.string "cfi_location"
    t.datetime "created_at", null: false
    t.text "note"
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["book_id"], name: "index_bookmarks_on_book_id"
    t.index ["user_id", "book_id"], name: "index_bookmarks_on_user_id_and_book_id"
    t.index ["user_id"], name: "index_bookmarks_on_user_id"
  end

  create_table "books", force: :cascade do |t|
    t.string "author"
    t.string "cover_image_path"
    t.datetime "created_at", null: false
    t.text "description"
    t.datetime "discovered_at"
    t.string "file_hash"
    t.string "file_path"
    t.integer "file_size"
    t.string "isbn"
    t.string "language"
    t.text "locations_json"
    t.date "published_date"
    t.string "publisher"
    t.string "title"
    t.datetime "updated_at", null: false
    t.index ["author"], name: "index_books_on_author"
    t.index ["file_hash"], name: "index_books_on_file_hash", unique: true
    t.index ["title"], name: "index_books_on_title"
  end

  create_table "reading_sessions", force: :cascade do |t|
    t.integer "book_id", null: false
    t.string "cfi_location"
    t.boolean "completed"
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "last_read_at"
    t.integer "progress_percentage"
    t.datetime "updated_at", null: false
    t.integer "user_id", null: false
    t.index ["book_id"], name: "index_reading_sessions_on_book_id"
    t.index ["user_id", "book_id"], name: "index_reading_sessions_on_user_id_and_book_id", unique: true
    t.index ["user_id", "last_read_at"], name: "index_reading_sessions_on_user_id_and_last_read_at"
    t.index ["user_id"], name: "index_reading_sessions_on_user_id"
  end

  create_table "sessions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "ip_address"
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.integer "user_id", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "bookmarks", "books"
  add_foreign_key "bookmarks", "users"
  add_foreign_key "reading_sessions", "books"
  add_foreign_key "reading_sessions", "users"
  add_foreign_key "sessions", "users"
end
