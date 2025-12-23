class Bookmark < ApplicationRecord
  belongs_to :user
  belongs_to :book

  validates :cfi_location, presence: true
end
