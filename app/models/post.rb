class Post < ApplicationRecord
  extend Remembered

  PAGES = "app/views/posts/content"

  before_create :set_slug_to_default

  def to_param
    return nil unless persisted?
    slug
  end

  # When several share the date, previous and next both give the one that was added first.
  def previous
    Post.newest_first.select { |post| post.date < date }.max_by { |post| [post.date, -post.id] }
  end

  def next
    Post.newest_first.select { |post| post.date > date }.min_by { |post| [post.date, post.id] }
  end

  private

  def set_slug_to_default
    self.slug = "#{self.date.to_s&.parameterize}-#{self.title&.parameterize}"
  end
end
