class BookmarksController < ApplicationController
  before_action :resume_session

  def create
    @bookmark = Current.user.bookmarks.build(bookmark_params)

    if @bookmark.save
      render json: { success: true, bookmark: @bookmark }
    else
      render json: { success: false, errors: @bookmark.errors }, status: :unprocessable_entity
    end
  end

  def destroy
    @bookmark = Current.user.bookmarks.find(params[:id])
    @bookmark.destroy

    render json: { success: true }
  end

  private

  def bookmark_params
    params.require(:bookmark).permit(:book_id, :cfi_location, :note)
  end
end
