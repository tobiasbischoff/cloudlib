class EpubMetadataExtractor
  def initialize(file_path)
    @file_path = file_path
    @epub = EPUB::Parser.parse(file_path)
  end

  def extract
    {
      title: extract_title,
      author: extract_author,
      publisher: @epub.metadata.publishers.first&.to_s,
      isbn: extract_isbn,
      description: @epub.metadata.description&.to_s,
      language: @epub.metadata.languages.first&.to_s,
      published_date: extract_published_date,
      file_size: File.size(@file_path),
      file_hash: Digest::SHA256.file(@file_path).hexdigest
    }
  rescue => e
    Rails.logger.error("EPUB parsing failed for #{@file_path}: #{e.message}")
    fallback_metadata
  end

  def extract_cover_image
    return nil unless @epub.cover_image

    # Save cover image to public/covers
    cover_dir = Rails.root.join("public", "covers")
    FileUtils.mkdir_p(cover_dir)

    file_hash = Digest::SHA256.file(@file_path).hexdigest
    cover_extension = image_extension
    cover_path = cover_dir.join("#{file_hash}.#{cover_extension}")

    File.binwrite(cover_path, @epub.cover_image.read)
    Rails.logger.info("Extracted cover using epub-parser")
    "/covers/#{File.basename(cover_path)}"
  rescue => e
    Rails.logger.error("Cover extraction failed for #{@file_path}: #{e.message}")
    # Fallback to manual extraction
    extract_cover_manually
  end

  private

  def extract_title
    @epub.metadata.title&.to_s || File.basename(@file_path, ".epub")
  end

  def extract_author
    @epub.metadata.creators.first&.to_s || "Unknown Author"
  end

  def extract_isbn
    @epub.metadata.identifiers.find { |id| id.scheme == "ISBN" }&.content
  end

  def extract_published_date
    date_string = @epub.metadata.date&.to_s
    Date.parse(date_string) rescue nil
  end

  def image_extension
    content_type = @epub.cover_image.media_type
    case content_type
    when "image/jpeg" then "jpg"
    when "image/png" then "png"
    when "image/gif" then "gif"
    else "jpg"
    end
  end

  def fallback_metadata
    # Parse filename for basic info if EPUB parsing fails
    filename = File.basename(@file_path, ".epub")
    {
      title: filename,
      author: "Unknown",
      file_size: File.size(@file_path),
      file_hash: Digest::SHA256.file(@file_path).hexdigest
    }
  end

  def extract_cover_manually
    require 'zip'
    require 'fileutils'
    require 'rexml/document'

    file_hash = Digest::SHA256.file(@file_path).hexdigest

    Zip::File.open(@file_path) do |zip_file|
      cover_entry_name = nil

      # Parse content.opf to find cover image
      opf_entry = zip_file.entries.find { |e| e.name.match?(/content\.opf$/i) }
      if opf_entry
        opf_content = opf_entry.get_input_stream.read
        doc = REXML::Document.new(opf_content)

        # Find item with id="cover-image" or properties="cover-image"
        REXML::XPath.each(doc, "//manifest/item[@id='cover-image' or @properties='cover-image']") do |item|
          href = item.attributes['href']
          if href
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
      end

      return nil unless cover_entry_name

      # Extract the cover image
      cover_dir = Rails.root.join("public", "covers")
      FileUtils.mkdir_p(cover_dir)

      entry = zip_file.find_entry(cover_entry_name)
      return nil unless entry

      cover_filename = "#{file_hash}#{File.extname(cover_entry_name)}"
      cover_path = cover_dir.join(cover_filename)

      File.binwrite(cover_path, entry.get_input_stream.read)
      Rails.logger.info("Extracted cover manually from #{cover_entry_name}")
      "/covers/#{cover_filename}"
    end
  rescue => e
    Rails.logger.warn("Manual cover extraction failed: #{e.message}")
    nil
  end
end
