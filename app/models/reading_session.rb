class ReadingSession < ApplicationRecord
  belongs_to :user
  belongs_to :book

  validates :user_id, uniqueness: { scope: :book_id }

  after_update :mark_completed_if_finished

  private

  def mark_completed_if_finished
    if progress_percentage == 100 && !completed?
      update_columns(completed: true, completed_at: Time.current)
    end
  end
end
