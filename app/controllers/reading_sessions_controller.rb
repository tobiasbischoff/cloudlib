class ReadingSessionsController < ApplicationController
  before_action :resume_session

  def update
    @session = Current.user.reading_sessions.find(params[:id])

    if @session.update(session_params)
      render json: { success: true }
    else
      render json: { success: false, errors: @session.errors }, status: :unprocessable_entity
    end
  end

  private

  def session_params
    params.require(:reading_session).permit(:cfi_location, :progress_percentage, :last_read_at, :completed, :completed_at)
  end
end
