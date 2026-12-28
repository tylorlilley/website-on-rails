# Keeps every post or game in the server's memory, so that the database can sleep while people read the site.
# Neon counts the time it is awake, and each query keeps it awake for at least 5 more minutes.
module Remembered
  # Returns all of them that have a date, newest first. Those from the same day go by when they were added.
  # One that is added on the Neon website shows up right away. Any other change made there shows up within a day,
  # or when the site restarts.
  def newest_first
    records = Rails.cache.read(table_name)
    return records if records && complete?(records)
    where.not(date: nil).order(date: :desc, id: :desc).to_a.tap { |all| Rails.cache.write(table_name, all, expires_in: 1.day) }
  end

  # Finds one by the slug or the id in its address.
  #
  # @raise ActiveRecord::RecordNotFound
  def find_remembered(slug_or_id)
    record = newest_first.find { |one| [one.slug, one.id.to_s].include?(slug_or_id) }
    raise ActiveRecord::RecordNotFound unless record
    record
  end

  private

  # Whether each page has its record. A new page is deployed before its record is added.
  def complete?(records)
    pages = Dir.glob("_*", base: self::PAGES).map { |filename| filename[/_([^.]+)/, 1] }
    (pages - records.map(&:slug)).empty?
  end
end
