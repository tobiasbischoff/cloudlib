class BooksController < ApplicationController
  before_action :resume_session

  def index
    @books = Book.recently_added.includes(:reading_sessions)
    @currently_reading = Current.user.reading_sessions
                                .where(completed: false)
                                .order(last_read_at: :desc)
                                .includes(:book)

    # Create a hash of book_id => reading_session for easy lookup
    @sessions_by_book = Current.user.reading_sessions.index_by(&:book_id)
  end

  def show
    @book = Book.find(params[:id])
    @reading_session = Current.user.reading_sessions.find_or_create_by(book: @book)
    @bookmarks = Current.user.bookmarks.where(book: @book).order(created_at: :desc)
  end

  def serve
    @book = Book.find(params[:id])

    # Security: Ensure user is authenticated
    unless Current.user
      head :unauthorized
      return
    end

    send_file @book.file_path,
              disposition: "inline",
              type: "application/epub+zip",
              filename: "#{@book.title}.epub"
  end

  def cache_locations
    @book = Book.find(params[:id])

    # Security: Ensure user is authenticated
    unless Current.user
      head :unauthorized
      return
    end

    if @book.update(locations_json: params[:locations_json])
      head :ok
    else
      head :unprocessable_entity
    end
  end

  def rescan
    # Security: Ensure user is authenticated
    unless Current.user
      head :unauthorized
      return
    end

    BookDiscoveryJob.perform_now
    redirect_to books_path, notice: "Bibliothek wurde neu gescannt!"
  end
end
