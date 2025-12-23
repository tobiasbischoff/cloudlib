class BookDiscoveryService
  BOOKS_DIR = Rails.root.join("books")

  def discover_new_books
    epub_files = Dir.glob(BOOKS_DIR.join("*.epub"))

    epub_files.each do |file_path|
      process_epub(file_path)
    end
  end

  private

  def process_epub(file_path)
    file_hash = Digest::SHA256.file(file_path).hexdigest

    # Skip if already in database
    return if Book.exists?(file_hash: file_hash)

    # Extract metadata
    begin
      extractor = EpubMetadataExtractor.new(file_path)
      metadata = extractor.extract
      cover_path = extractor.extract_cover_image
    rescue => e
      Rails.logger.warn("Failed to extract metadata from #{file_path}: #{e.message}")
      # Fallback: parse filename to extract author and title
      filename = File.basename(file_path, ".epub")

      # Try to parse "Author - Title" or "Author, Title" format
      if filename.match?(/^(.+?)\s*[-–]\s*(.+)$/)
        author, title = filename.split(/\s*[-–]\s*/, 2)
      elsif filename.match?(/^(.+?),\s*(.+)$/)
        author, title = filename.split(/,\s*/, 2)
      else
        # No recognizable pattern, use whole filename as title
        author = "Unknown"
        title = filename
      end

      metadata = {
        title: title.strip,
        author: author.strip,
        file_hash: file_hash,
        file_size: File.size(file_path)
      }

      # Try to extract cover image even if metadata failed
      cover_path = extract_cover_from_corrupted_epub(file_path, file_hash)
    end

    # Create book record
    Book.create!(
      **metadata,
      file_path: file_path,
      cover_image_path: cover_path,
      discovered_at: Time.current
    )

    Rails.logger.info("Discovered new book: #{metadata[:title]}")
  rescue => e
    Rails.logger.error("Failed to create book record for #{file_path}: #{e.message}")
  end

  def extract_cover_from_corrupted_epub(file_path, file_hash)
    require 'zip'
    require 'fileutils'
    require 'rexml/document'

    Zip::File.open(file_path) do |zip_file|
      cover_entry_name = nil

      # Strategy 1: Parse content.opf to find cover image marked with id="cover-image" or properties="cover-image"
      opf_entry = zip_file.entries.find { |e| e.name.match?(/content\.opf$/i) }
      if opf_entry
        opf_content = opf_entry.get_input_stream.read
        begin
          doc = REXML::Document.new(opf_content)

          # Find item with id="cover-image" or properties="cover-image"
          REXML::XPath.each(doc, "//manifest/item[@id='cover-image' or @properties='cover-image']") do |item|
            href = item.attributes['href']
            if href
              # Construct full path (usually OEBPS/Image.jpg)
              opf_dir = File.dirname(opf_entry.name)
              cover_entry_name = File.join(opf_dir, href)
              break
            end
          end

          # Alternative: Find meta tag pointing to cover
          unless cover_entry_name
            REXML::XPath.each(doc, "//metadata/meta[@name='cover']") do |meta|
              cover_id = meta.attributes['content']
              if cover_id
                REXML::XPath.each(doc, "//manifest/item[@id='#{cover_id}']") do |item|
                  href = item.attributes['href']
                  if href
                    opf_dir = File.dirname(opf_entry.name)
                    cover_entry_name = File.join(opf_dir, href)
                    break
                  end
                end
              end
            end
          end
        rescue => e
          Rails.logger.warn("Failed to parse OPF for cover: #{e.message}")
        end
      end

      # Strategy 2: Look for common cover image names
      unless cover_entry_name
        cover_candidates = [
          'cover.jpg', 'cover.jpeg', 'cover.png',
          'Cover.jpg', 'Cover.jpeg', 'Cover.png',
          'OEBPS/Images/cover.jpg', 'OEBPS/Images/cover.png',
          'OEBPS/images/cover.jpg', 'OEBPS/images/cover.png',
          'OEBPS/cover.jpg', 'OEBPS/cover.png'
        ]
        cover_entry_name = cover_candidates.find { |name| zip_file.find_entry(name) }
      end

      # Strategy 3: Get the first image file (fallback)
      unless cover_entry_name
        first_image = zip_file.entries.find do |entry|
          entry.name.match?(/\.(jpg|jpeg|png|gif)$/i) && !entry.directory?
        end
        cover_entry_name = first_image&.name
      end

      return nil unless cover_entry_name

      # Extract the cover image
      cover_dir = File.join(Rails.root, "public", "covers")
      FileUtils.mkdir_p(cover_dir)

      cover_filename = "#{file_hash}#{File.extname(cover_entry_name)}"
      cover_path = File.join(cover_dir, cover_filename)

      unless File.exist?(cover_path)
        entry = zip_file.find_entry(cover_entry_name)
        if entry
          File.binwrite(cover_path, entry.get_input_stream.read)
          Rails.logger.info("Extracted cover from #{cover_entry_name}")
        end
      end

      "/covers/#{cover_filename}"
    end
  rescue => e
    Rails.logger.warn("Failed to extract cover from corrupted EPUB: #{e.message}")
    nil
  end
end
