class BookDiscoveryJob < ApplicationJob
  queue_as :default

  def perform
    BookDiscoveryService.new.discover_new_books
  end
end
