# Automatically discover books on server startup
Rails.application.config.after_initialize do
  # Only run in non-test environments and when database is ready
  unless Rails.env.test?
    begin
      # Wait for database to be ready
      ActiveRecord::Base.connection

      # Run book discovery in background thread to not block server startup
      Thread.new do
        sleep 2 # Wait 2 seconds for server to fully start
        BookDiscoveryJob.perform_now
        Rails.logger.info "📚 Book discovery completed on server startup"
      end
    rescue StandardError => e
      Rails.logger.warn "Book discovery on startup failed: #{e.message}"
    end
  end
end
