class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :reading_sessions, dependent: :destroy
  has_many :books, through: :reading_sessions
  has_many :bookmarks, dependent: :destroy

  normalizes :email_address, with: ->(e) { e.strip.downcase }
end
