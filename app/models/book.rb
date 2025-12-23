class Book < ApplicationRecord
  has_many :reading_sessions, dependent: :destroy
  has_many :users, through: :reading_sessions
  has_many :bookmarks, dependent: :destroy

  validates :title, :file_path, :file_hash, presence: true
  validates :file_hash, uniqueness: true

  scope :recently_added, -> { order(discovered_at: :desc) }
  scope :by_author, ->(author) { where("author LIKE ?", "%#{sanitize_sql_like(author)}%") }

  def cover_url
    cover_image_path || "/images/default-book-cover.png"
  end
end
